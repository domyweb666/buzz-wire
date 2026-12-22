class_name StageScenery
extends Node3D
## 鐵絲周圍所有只管好看的東西：背景、機台、支架、起點終點的柱子、鐵絲的光暈、火花。
##
## Game 只在三個時刻通知它：換關、碰到、過關。這裡的東西都不參與判定。

const BACKDROP_SHADER := preload("res://features/run/factory_backdrop.gdshader")
const GLOW_SHADER := preload("res://features/wire/glow_tube.gdshader")
## 背景放在所有東西的最後面
const BACKDROP_DEPTH := -4.0
## 鐵絲外面那一圈暖色光暈伸到離中心線多遠。光暈是另外疊的一層，只發光、不參與判定。
const HALO_RADIUS := 0.17
## 光暈整圈退到鐵絲後面：它只從鐵絲的兩側露出來，不會疊在鐵絲上把鍍鉻的反光蓋成一片白。
## 要退得比「光暈半徑的平方減鐵絲半徑的平方」開根號（0.157）還多。
const HALO_DEPTH := -0.16

var _base: MachineBase
var _posts: EndPosts
var _sparks: HitSparks
var _halo: MeshInstance3D
var _brackets: Node3D


func _ready() -> void:
	var backdrop := StageLook.new_painted_strip(BACKDROP_SHADER, 0.0, StageLook.VIEW_HEIGHT)
	backdrop.position.z = BACKDROP_DEPTH
	add_child(backdrop)
	_base = MachineBase.new()
	add_child(_base)
	_posts = EndPosts.new()
	add_child(_posts)
	var halo_material := ShaderMaterial.new()
	halo_material.shader = GLOW_SHADER
	_halo = MeshInstance3D.new()
	_halo.material_override = halo_material
	_halo.position.z = HALO_DEPTH
	add_child(_halo)
	_sparks = HitSparks.new()
	add_child(_sparks)


## 換關或重來的時候叫：照這一關的鐵絲把光暈、支架、柱子擺好，上一局的火花收掉。
func dress(path: WirePath) -> void:
	# 光暈用的就是鐵絲那一串點，只是管子比較粗
	_halo.mesh = WireMesh.build(path.points(), HALO_RADIUS)
	if _brackets != null:
		_brackets.queue_free()
	_brackets = WireBrackets.build(path)
	add_child(_brackets)
	_posts.place(path.point_at(0.0), path.point_at(path.end_meters()))
	_sparks.clear()
	_base.calm()


## 碰到的時候叫。火花爆在環碰到鐵絲的那一點。
func show_hit(contact: Vector3) -> void:
	_sparks.burst_hit(contact)
	_base.flicker()


## 過關的時候叫。
func show_cleared() -> void:
	_posts.cheer()
	_sparks.burst_cheer(_posts.lamp_top())
