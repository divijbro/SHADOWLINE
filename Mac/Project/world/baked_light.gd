class_name BakedLight
extends Resource
## Indirect light baked on a 3D grid. The surface shader samples it, so bounced light costs one
## texture read on every renderer, including Compatibility on weak or virtual GPUs.

@export var origin := Vector3.ZERO
@export var extent := Vector3.ONE
@export var cells := Vector3i.ONE
@export var data := PackedByteArray()


func texture() -> ImageTexture3D:
	var slices: Array[Image] = []
	var n := cells.x * cells.y * 8
	for z in cells.z:
		slices.append(Image.create_from_data(cells.x, cells.y, false, Image.FORMAT_RGBAH, data.slice(z * n, (z + 1) * n)))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RGBAH, cells.x, cells.y, cells.z, false, slices)
	return t
