# Credits

Текстуры, HDRI и часть реквизита — Poly Haven, лицензия CC0. Страница каждого ассета: `https://polyhaven.com/a/<slug>`.

Текстуры 1K (цвет, normal, roughness):

- concrete_floor_damaged_01
- concrete_block_wall
- rusty_metal_02
- gravel_ground_01
- asphalt_02
- forrest_ground_01
- withered_grass
- brick_wall_02
- wood_floor_worn
- rusty_painted_metal
- corrugated_iron
- peeling_painted_wall

Небо, только чистый sky (без земли в кадре):

- overcast_soil_puresky — стройка
- kloofendal_misty_morning_puresky — лес
- kloofendal_48d_partly_cloudy_puresky — мост и фон меню

Модели реквизита, glTF 1K:

- Barrel_01
- barrel_03
- wooden_crate_01
- handsaw_wood
- planter_pot_clay
- moon_rock_02
- moon_rock_03
- industrial_pipe_lamp
- wooden_bucket_01
- plastic_monobloc_chair_01
- painted_wooden_bench
- adjustable_wrench
- wooden_ladder

Свои модели, собраны в Blender (`tools/make_models.py`), без чужой геометрии: whoop, 3 дюйма, 5 дюймов, дерево, куст, экскаватор. Пропеллеры — отдельные узлы `Prop0`–`Prop3`.

Свои картинки (`tools/gen_details.py`): карбон, листья, травинки, маска грязи, постеры, пятна, лужи, паутина, следы. Шейдеры износа, травы, воды, стекла, пыли, плёнки и меню написаны для этой игры.

Звуки моторов, ветра, гула, листвы, скрипа и щелчков синтезируются в `game/scripts/synth.gd` (детерминированный шум, 22050 Гц, 16 бит, моно). Чужих сэмплов нет.

- Godot Engine 4.8 — MIT License — https://godotengine.org/
- godot-cpp 10.0.1 — MIT License — https://github.com/godotengine/godot-cpp
- Poly Haven assets above — CC0 — https://polyhaven.com/license

Кривая стиков повторяет опубликованную формулу Betaflight `applyBetaflightRates` (RC Rate, Super Rate, Expo). Исходный код Betaflight в репозиторий не копировался.
