class_name IsoGrid
extends RefCounted
## Logical grid remains square for generation and A*. Rendering uses a 2:1 isometric projection.
const TILE_W := 64.0
const TILE_H := 32.0

static func cell_to_world(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * TILE_W * 0.5, (cell.x + cell.y) * TILE_H * 0.5)

static func cell_center(cell: Vector2i) -> Vector2:
	return cell_to_world(Vector2(cell) + Vector2(0.5, 0.5))

static func world_to_cell(world: Vector2) -> Vector2i:
	var gx := world.x / TILE_W + world.y / TILE_H
	var gy := world.y / TILE_H - world.x / TILE_W
	return Vector2i(floori(gx), floori(gy))

static func map_center() -> Vector2:
	return cell_to_world(Vector2(96, 96))
