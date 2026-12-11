extends RefCounted
## One table of the real places of story one. The world geometry and the story
## runner both read from here, so a place can never be in two different spots.

const YARD := Vector3(0.0, 0.0, 0.0)
const FUEL := Vector3(-7.0, 0.0, 10.0)
const SCENT := Vector3(-4.2, 0.0, 6.5)
const GATE := Vector3(0.0, 0.0, 20.0)
const STATION := Vector3(10.0, 0.0, 26.0)
const TICKET := Vector3(11.8, 0.0, 27.0)
const UNDERPASS := Vector3(16.0, 0.0, 33.0)
const CARRIAGE := Vector3(19.0, 0.0, 40.0)
const SHOP := Vector3(12.0, 0.0, 48.0)
const FOREST := Vector3(-1.0, 0.0, 55.0)
const FOREST_GEN := Vector3(-5.0, 0.0, 59.0)

## The road the night follows, for the map screen and the walk.
const ROUTE := [
	Vector3(0.0, 0.0, 2.0),
	Vector3(-3.0, 0.0, 6.0),
	Vector3(-7.0, 0.0, 10.0),
	Vector3(-5.0, 0.0, 15.0),
	Vector3(0.0, 0.0, 20.0),
	Vector3(6.0, 0.0, 23.0),
	Vector3(10.0, 0.0, 26.0),
	Vector3(13.0, 0.0, 29.0),
	Vector3(16.0, 0.0, 33.0),
	Vector3(17.5, 0.0, 36.5),
	Vector3(19.0, 0.0, 40.0),
	Vector3(17.0, 0.0, 44.0),
	Vector3(12.0, 0.0, 48.0),
	Vector3(6.0, 0.0, 51.0),
	Vector3(-1.0, 0.0, 55.0),
	Vector3(-5.0, 0.0, 59.0),
]
