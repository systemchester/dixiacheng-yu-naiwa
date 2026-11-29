extends Node2D
## 一次性取证探针 v2：普通混合渲染 v4 抠白刀光，实拍保存 PNG 供像素分析。
## 运行：Godot_4.7.1.exe --path . res://_selftest/mul_probe.tscn（非 headless，需 GPU）

func _ready() -> void:
    var tex: Texture2D = load("res://art/fx_crush_blade.png")
    var bg := ColorRect.new()
    bg.color = Color(0.13, 0.09, 0.16)   # 暗紫地窖底
    bg.size = Vector2(512, 320)
    bg.position = Vector2(20, 20)
    add_child(bg)
    for i: int in [7, 14]:               # tile7=charge满刃 tile14=land血爆
        var at := AtlasTexture.new()
        at.atlas = tex
        at.region = Rect2(i * 512, 0, 512, 320)
        var s := Sprite2D.new()
        s.texture = at
        s.centered = false               # 无材质 = 普通混合
        s.position = Vector2(20, 20)
        s.z_index = 1
        add_child(s)
    await RenderingServer.frame_post_draw
    var img := get_viewport().get_texture().get_image()
    img.save_png("res://_selftest/out_mul_probe.png")
    print("[probe] saved ", img.get_size())
    get_tree().quit()
