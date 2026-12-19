class_name NavRegionBaker
extends NavigationRegion3D


func _ready() -> void:
	call_deferred("_bake_if_needed")


func _bake_if_needed() -> void:
	if navigation_mesh == null:
		return
	if navigation_mesh.get_polygon_count() == 0:
		bake_navigation_mesh(false)
