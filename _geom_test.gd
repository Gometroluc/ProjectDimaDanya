extends SceneTree

func _init() -> void:
	var lvl: InfiniteLevel = InfiniteLevel.new()
	var a := PackedVector2Array([Vector2(0, 0), Vector2(40, 0), Vector2(40, 30), Vector2(0, 30)])
	var b := PackedVector2Array([Vector2(20, 10), Vector2(60, 10), Vector2(60, 40), Vector2(20, 40)])
	var c := PackedVector2Array([Vector2(100, 0), Vector2(120, 0), Vector2(120, 20), Vector2(100, 20)])
	var union_ab: Array[PackedVector2Array] = lvl._union_polygons([a, b])
	var union_all: Array[PackedVector2Array] = lvl._union_polygons([a, b, c])
	print("union ab ", union_ab.size())
	print("union all ", union_all.size())
	var separate := 0
	for poly in [a, b]:
		separate += lvl._pit_shadow_bands(poly).size()
	var combined := 0
	for part in union_ab:
		combined += lvl._pit_shadow_bands(part).size()
	print("shadow pieces separate ", separate, " combined ", combined)
	var area_sep := 0.0
	for poly in [a, b]:
		for band in lvl._pit_shadow_bands(poly):
			area_sep += _area(band)
	var area_union := 0.0
	for part in union_ab:
		for band in lvl._pit_shadow_bands(part):
			area_union += _area(band)
	print("shadow area separate ", area_sep, " union ", area_union)
	quit()

func _area(poly: PackedVector2Array) -> float:
	var acc := 0.0
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		acc += p.x * q.y - q.x * p.y
	return absf(acc) * 0.5
