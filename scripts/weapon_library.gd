class_name WeaponLibrary
extends RefCounted

const SUPPORTED_SCHEMA_VERSION := 1
const DEFAULT_MANIFEST_PATH := "res://weapon-library/manifest.json"
const MAX_GUIDE_RANGE := 3400.0

const TEMPLATE_FIELDS := [
    "id",
    "schema_version",
    "display_name",
    "tags",
    "fire_mode",
    "pattern_id",
    "delivery_type",
    "hook_ids",
    "rpm",
    "projectile_id",
    "speed",
    "gravity_scale",
    "lifetime",
    "base_damage",
    "damage_type",
    "falloff_curve_id",
    "crit_profile_id",
    "pellet_count",
    "spread_profile_id",
    "penetration_profile_id",
    "infinite_ammo",
    "min_damage",
    "max_damage",
    "role",
    "description",
    "advantage",
    "tradeoff",
    "ammo_model",
    "magazine_size",
    "reserve_ammo",
    "reload_time",
    "resource_regen",
    "ammo_cost",
    "guide_range",
    "switch_time",
    "spread_degrees",
    "structure_damage_multiplier",
    "camera_shake_multiplier",
    "hud_color",
    "fire_sound",
    "reload_sound",
    "traits"
]
const WEAPON_FIELDS := [
    "id",
    "template_id",
    "schema_version",
    "display_name",
    "tags",
    "fire_mode",
    "pattern_id",
    "delivery_type",
    "hook_ids",
    "rpm",
    "projectile_id",
    "speed",
    "gravity_scale",
    "lifetime",
    "base_damage",
    "damage_type",
    "falloff_curve_id",
    "crit_profile_id",
    "pellet_count",
    "spread_profile_id",
    "penetration_profile_id",
    "infinite_ammo",
    "min_damage",
    "max_damage",
    "role",
    "description",
    "advantage",
    "tradeoff",
    "ammo_model",
    "magazine_size",
    "reserve_ammo",
    "reload_time",
    "resource_regen",
    "ammo_cost",
    "guide_range",
    "switch_time",
    "spread_degrees",
    "structure_damage_multiplier",
    "camera_shake_multiplier",
    "hud_color",
    "fire_sound",
    "reload_sound",
    "traits"
]
const MANIFEST_FIELDS := [
    "schema_version",
    "library_version",
    "formula_version",
    "templates",
    "weapons",
    "curves",
    "hooks"
]

var _templates: Dictionary = {}
var _weapons: Dictionary = {}
var _weapon_order: Array[String] = []
var library_version := ""
var formula_version := ""
var content_hash := 0

func load_default() -> Dictionary:
    return load_manifest(DEFAULT_MANIFEST_PATH)

func load_manifest(path: String) -> Dictionary:
    _templates.clear()
    _weapons.clear()
    _weapon_order.clear()
    var errors: Array[String] = []
    var warnings: Array[String] = []
    var loaded_template_records: Array = []
    var loaded_weapon_records: Array = []
    var manifest_result := _read_json(path)
    if not manifest_result.get("ok", false):
        return manifest_result
    var manifest: Dictionary = manifest_result["data"]
    errors.append_array(_unknown_field_errors(manifest, MANIFEST_FIELDS, "manifest"))
    if int(manifest.get("schema_version", -1)) != SUPPORTED_SCHEMA_VERSION:
        errors.append("manifest.schema_version is unsupported")
    library_version = str(manifest.get("library_version", ""))
    formula_version = str(manifest.get("formula_version", ""))
    if library_version.is_empty():
        errors.append("manifest.library_version is required")
    if formula_version.is_empty():
        errors.append("manifest.formula_version is required")

    var curve_ids: Array = manifest.get("curves", [])
    var hook_ids: Array = manifest.get("hooks", [])
    for template_path in manifest.get("templates", []):
        var template_result := _read_json(str(template_path))
        if not template_result.get("ok", false):
            errors.append_array(template_result.get("errors", []))
            continue
        var template_record: Dictionary = template_result["data"]
        loaded_template_records.append(template_record.duplicate(true))
        var template_errors := validate_template_record(template_record)
        if _templates.has(str(template_record.get("id", ""))):
            template_errors.append("duplicate template id: %s" % template_record.get("id", ""))
        if template_errors.is_empty():
            _templates[str(template_record["id"])] = template_record.duplicate(true)
        else:
            errors.append_array(template_errors)

    for weapon_path in manifest.get("weapons", []):
        var weapon_result := _read_json(str(weapon_path))
        if not weapon_result.get("ok", false):
            errors.append_array(weapon_result.get("errors", []))
            continue
        var weapon_record: Dictionary = weapon_result["data"]
        loaded_weapon_records.append(weapon_record.duplicate(true))
        var weapon_errors := validate_weapon_record(weapon_record)
        var weapon_id := str(weapon_record.get("id", ""))
        if _weapons.has(weapon_id):
            weapon_errors.append("duplicate weapon id: %s" % weapon_id)
        var template_id := str(weapon_record.get("template_id", ""))
        if not _templates.has(template_id):
            weapon_errors.append("unknown template reference: %s" % template_id)
        if not weapon_errors.is_empty():
            errors.append_array(weapon_errors)
            continue
        var compiled: Dictionary = _templates[template_id].duplicate(true)
        for key in weapon_record:
            if key != "template_id":
                compiled[key] = weapon_record[key]
        var compiled_errors := validate_template_record(compiled)
        compiled_errors.append_array(_validate_compiled_references(compiled, curve_ids, hook_ids))
        if not compiled_errors.is_empty():
            errors.append_array(compiled_errors)
            continue
        compiled["shot_interval"] = 60.0 / float(compiled["rpm"])
        _deep_freeze(compiled)
        _weapons[weapon_id] = compiled
        _weapon_order.append(weapon_id)

    if _templates.is_empty():
        errors.append("weapon library has no valid templates")
    if _weapons.is_empty():
        errors.append("weapon library has no valid weapons")
    if not errors.is_empty():
        _weapons.clear()
        _weapon_order.clear()
        return {"ok": false, "errors": errors, "warnings": warnings}

    content_hash = compute_content_hash(manifest, loaded_template_records, loaded_weapon_records)
    return {
        "ok": true,
        "errors": errors,
        "warnings": warnings,
        "library_version": library_version,
        "formula_version": formula_version,
        "content_hash": content_hash
    }

func require_weapon(weapon_id: String) -> Dictionary:
    if not _weapons.has(weapon_id):
        push_error("Unknown weapon id: %s" % weapon_id)
        return {}
    return _weapons[weapon_id]

func get_weapon_ids() -> Array[String]:
    return _weapon_order.duplicate()

func get_template_source(template_id: String) -> Dictionary:
    if not _templates.has(template_id):
        return {}
    return _templates[template_id].duplicate(true)

func compute_content_hash(manifest: Dictionary, template_records: Array, weapon_records: Array) -> int:
    return hash(_canonicalize({
        "manifest": manifest,
        "templates": template_records,
        "weapons": weapon_records
    }))

func validate_template_record(record: Dictionary) -> Array[String]:
    var errors := _unknown_field_errors(record, TEMPLATE_FIELDS, "template")
    for required in [
        "id",
        "schema_version",
        "fire_mode",
        "pattern_id",
        "delivery_type",
        "rpm",
        "speed",
        "lifetime",
        "base_damage",
        "damage_type",
        "falloff_curve_id",
        "crit_profile_id",
        "pellet_count",
        "spread_profile_id",
        "penetration_profile_id",
        "display_name",
        "advantage",
        "tradeoff",
        "ammo_model",
        "magazine_size",
        "reserve_ammo",
        "reload_time",
        "ammo_cost",
        "guide_range",
        "switch_time",
        "spread_degrees",
        "structure_damage_multiplier",
        "hud_color",
        "traits"
    ]:
        if not record.has(required):
            errors.append("template.%s is required" % required)
    if int(record.get("schema_version", -1)) != SUPPORTED_SCHEMA_VERSION:
        errors.append("template.schema_version is unsupported")
    var rpm_value := float(record.get("rpm", 0.0))
    if not is_finite(rpm_value) or rpm_value <= 0.0:
        errors.append("template.rpm must be finite and greater than zero")
    var damage_value := float(record.get("base_damage", -1.0))
    if not is_finite(damage_value) or damage_value < 0.0:
        errors.append("template.base_damage must be finite and non-negative")
    var speed_value := float(record.get("speed", -1.0))
    if not is_finite(speed_value) or speed_value < 0.0:
        errors.append("template.speed must be finite and non-negative")
    var lifetime_value := float(record.get("lifetime", 0.0))
    if not is_finite(lifetime_value) or lifetime_value <= 0.0:
        errors.append("template.lifetime must be finite and greater than zero")
    var pellet_count := int(record.get("pellet_count", 0))
    if pellet_count < 1 or pellet_count > 32:
        errors.append("template.pellet_count must be between 1 and 32")
    if str(record.get("delivery_type", "")) not in ["projectile", "hitscan"]:
        errors.append("template.delivery_type is unsupported")
    errors.append_array(_validate_runtime_fields(record, "template"))
    return errors

func validate_weapon_record(record: Dictionary) -> Array[String]:
    var errors := _unknown_field_errors(record, WEAPON_FIELDS, "weapon")
    for required in ["id", "template_id", "schema_version"]:
        if not record.has(required) or str(record.get(required, "")).is_empty():
            errors.append("weapon.%s is required" % required)
    if int(record.get("schema_version", -1)) != SUPPORTED_SCHEMA_VERSION:
        errors.append("weapon.schema_version is unsupported")
    if record.has("rpm"):
        var rpm_value := float(record["rpm"])
        if not is_finite(rpm_value) or rpm_value <= 0.0:
            errors.append("weapon.rpm must be finite and greater than zero")
    if record.has("base_damage"):
        var damage_value := float(record["base_damage"])
        if not is_finite(damage_value) or damage_value < 0.0:
            errors.append("weapon.base_damage must be finite and non-negative")
    if record.has("speed"):
        var speed_value := float(record["speed"])
        if not is_finite(speed_value) or speed_value < 0.0:
            errors.append("weapon.speed must be finite and non-negative")
    if record.has("lifetime"):
        var lifetime_value := float(record["lifetime"])
        if not is_finite(lifetime_value) or lifetime_value <= 0.0:
            errors.append("weapon.lifetime must be finite and greater than zero")
    if record.has("pellet_count"):
        var pellet_count := int(record["pellet_count"])
        if pellet_count < 1 or pellet_count > 32:
            errors.append("weapon.pellet_count must be between 1 and 32")
    errors.append_array(_validate_runtime_fields(record, "weapon", true))
    return errors

func _validate_runtime_fields(
    record: Dictionary,
    prefix: String,
    optional: bool = false
) -> Array[String]:
    var errors: Array[String] = []
    if not optional or record.has("ammo_model"):
        if str(record.get("ammo_model", "")) not in ["magazine", "energy"]:
            errors.append("%s.ammo_model is unsupported" % prefix)
    if not optional or record.has("magazine_size"):
        if int(record.get("magazine_size", 0)) <= 0:
            errors.append("%s.magazine_size must be greater than zero" % prefix)
    if not optional or record.has("reserve_ammo"):
        if int(record.get("reserve_ammo", -2)) < -1:
            errors.append("%s.reserve_ammo must be -1 or greater" % prefix)
    if not optional or record.has("reload_time"):
        if float(record.get("reload_time", -1.0)) < 0.0:
            errors.append("%s.reload_time must be non-negative" % prefix)
    if not optional or record.has("ammo_cost"):
        if float(record.get("ammo_cost", 0.0)) <= 0.0:
            errors.append("%s.ammo_cost must be greater than zero" % prefix)
    if not optional or record.has("guide_range"):
        var range_value := float(record.get("guide_range", 0.0))
        if range_value <= 0.0 or range_value > MAX_GUIDE_RANGE:
            errors.append(
                "%s.guide_range must be between 1 and %s" % [
                    prefix,
                    MAX_GUIDE_RANGE,
                ]
            )
    if not optional or record.has("switch_time"):
        var switch_value := float(record.get("switch_time", 0.0))
        if switch_value < 0.05 or switch_value > 0.55:
            errors.append("%s.switch_time must be between 0.05 and 0.55" % prefix)
    if not optional or record.has("spread_degrees"):
        var spread_value := float(record.get("spread_degrees", -1.0))
        if spread_value < 0.0 or spread_value > 30.0:
            errors.append("%s.spread_degrees must be between 0 and 30" % prefix)
    if not optional or record.has("structure_damage_multiplier"):
        if float(record.get("structure_damage_multiplier", 0.0)) <= 0.0:
            errors.append(
                "%s.structure_damage_multiplier must be greater than zero" % prefix
            )
    if not optional or record.has("camera_shake_multiplier"):
        var shake_multiplier := float(record.get("camera_shake_multiplier", -1.0))
        if shake_multiplier < 0.0 or shake_multiplier > 2.0:
            errors.append(
                "%s.camera_shake_multiplier must be between 0 and 2" % prefix
            )
    if not optional or record.has("hud_color"):
        var color_text := str(record.get("hud_color", ""))
        if color_text.length() != 7 or not color_text.begins_with("#"):
            errors.append("%s.hud_color must use #RRGGBB" % prefix)
    if not optional or record.has("traits"):
        if not record.get("traits", []) is Array:
            errors.append("%s.traits must be an array" % prefix)
    return errors

func _validate_compiled_references(record: Dictionary, curve_ids: Array, hook_ids: Array) -> Array[String]:
    var errors: Array[String] = []
    for field in ["falloff_curve_id", "crit_profile_id", "spread_profile_id", "penetration_profile_id"]:
        var reference := str(record.get(field, ""))
        if reference not in curve_ids:
            errors.append("unknown %s reference: %s" % [field, reference])
    for hook_id in record.get("hook_ids", []):
        if hook_id not in hook_ids:
            errors.append("unknown hook reference: %s" % hook_id)
    return errors

func _unknown_field_errors(record: Dictionary, allowed_fields: Array, prefix: String) -> Array[String]:
    var errors: Array[String] = []
    for key in record:
        if key not in allowed_fields:
            errors.append("%s contains unknown field: %s" % [prefix, key])
    return errors

func _read_json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {"ok": false, "errors": ["missing weapon library file: %s" % path], "warnings": []}
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not parsed is Dictionary:
        return {"ok": false, "errors": ["invalid JSON object: %s" % path], "warnings": []}
    return {"ok": true, "data": parsed, "errors": [], "warnings": []}

func _deep_freeze(value: Variant) -> void:
    if value is Dictionary:
        for key in value:
            _deep_freeze(value[key])
        value.make_read_only()
    elif value is Array:
        for item in value:
            _deep_freeze(item)
        value.make_read_only()

func _canonicalize(value: Variant) -> String:
    if value is Dictionary:
        var keys: Array = value.keys()
        keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
        var pairs: PackedStringArray = []
        for key in keys:
            pairs.append("%s:%s" % [JSON.stringify(str(key)), _canonicalize(value[key])])
        return "{%s}" % ",".join(pairs)
    if value is Array:
        var items: PackedStringArray = []
        for item in value:
            items.append(_canonicalize(item))
        return "[%s]" % ",".join(items)
    return JSON.stringify(value)
