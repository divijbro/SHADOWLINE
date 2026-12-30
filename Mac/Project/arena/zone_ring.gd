class_name ZoneRing
extends MeshInstance3D
## The low glowing wall around a zone, in the colour of whoever holds it.

const TALL := 1.1


func _ready() -> void:
	var c := CylinderMesh.new()
	c.top_radius = ArenaMatch.ZONE_REACH
	c.bottom_radius = ArenaMatch.ZONE_REACH
	c.height = TALL
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 48
	c.rings = 1
	mesh = c
	position.y += TALL * 0.5 - 0.25
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	gi_mode = GI_MODE_DISABLED
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m
	tint(Color(0.80, 0.83, 0.86))


func tint(c: Color) -> void:
	(material_override as StandardMaterial3D).albedo_color = Color(c, 0.22)
