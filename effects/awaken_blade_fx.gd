class_name AwakenBladeFx
extends Node2D

const PixelFX := preload("res://effects/pixel_fx.gd")

## 觉醒挂刀：奶蛙背后的觉醒刀 + 生成闪光序列。
## 闪光 = sword-dodge.img 4~8 帧（黑底，key_black「反向叠」反解透明底，Normal 渲染），
## 按素材原序 4→8 播一次（爆闪开场→显刀形→红轮廓收敛），播完只留刀本体。
## 刀本体 = 觉醒刀.png（透明底单图），挂在角色身后（默认朝右 → 刀在左侧）。
## 挂 player.sprite 子节点：跟随角色位置与跳跃高度；facing 由 player 每帧 sync（走动转身换边）。

const FLASH_FRAMES: SpriteFrames = preload("res://art/fx_awaken_flash_frames.tres")
const BLADE_TEX: Texture2D = preload("res://art/fx_awaken_blade.png")
## 刀中心相对角色原点的偏移（x 沿 facing 镜像：负值 = 背后侧）。估放初值，游戏内截图微调。
const BLADE_OFFSET := Vector2(-30.0, -70.0)
## 刀与角色同层（z=0）但 show_behind_parent 画在角色之前 → 角色身后、背景之上。
## 实证教训（2026-11-22 游戏内）：z=-1 会被 z=0 的整层背景盖住——刀完全不可见，
## 而闪光 z=2 正常可见，现象即层级错误。闪光保持 z=2（角色之上）。
const BLADE_Z := 0
const FLASH_Z := 2

var _blade: Sprite2D
var _flash: AnimatedSprite2D


static func spawn(parent: Node) -> AwakenBladeFx:
	var fx: AwakenBladeFx = AwakenBladeFx.new()
	fx.show_behind_parent = true  # fx 子树画在 player.sprite 之前：刀垫在角色身后
	parent.add_child(fx)
	fx._blade = Sprite2D.new()
	fx._blade.texture = BLADE_TEX
	fx._blade.z_index = BLADE_Z
	fx.add_child(fx._blade)
	fx._flash = AnimatedSprite2D.new()
	fx._flash.sprite_frames = FLASH_FRAMES
	fx._flash.z_index = FLASH_Z
	fx._flash.animation_finished.connect(fx._flash.hide)
	fx.add_child(fx._flash)
	PixelFX.play_clip(fx._flash,&"default")
	FxTuner.apply(fx, &"awaken_blade", 1)
	return fx


## 每帧由 player 调用：走动转身时刀换边并镜像（原贴图刃朝右，facing>0 时刀在背后左侧）。
func set_facing(facing: int) -> void:
	var cfg: Dictionary = FxTuner.get_override(&"awaken_blade")
	var off: Vector2 = cfg.get("offset", BLADE_OFFSET) if not cfg.is_empty() else BLADE_OFFSET
	position = Vector2(off.x * float(facing), off.y)
	var mirrored := facing < 0
	_blade.flip_h = mirrored
	_flash.flip_h = mirrored
