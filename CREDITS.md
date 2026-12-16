# Credits

Шрифт меню — DejaVu Sans Mono (кириллица), лицензия Bitstream Vera. Текст лицензии: `game/assets/fonts/DejaVu-copyright.txt`. Щелчки меню синтезируются в игре, отдельных сэмплов нет.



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
Набор 2K для пресета «Ультра» (`game/assets/textures/ultra/`, цвет, normal GL, roughness, displacement, JPEG). В игре на один материал вешаются два варианта, остальные дают разницу между картами. Сжатие VRAM (S3TC/BPTC и ETC2/ASTC) ставит импорт Godot. Исходники CC0.

Poly Haven, `https://polyhaven.com/a/<id>`:

- asphalt: asphalt_02, asphalt_04, asphalt_05, asphalt_pit_lane, worn_asphalt
- concrete: concrete_floor_damaged_01, concrete_floor_worn_001, worn_concrete_floor, concrete_wall_001, cracked_concrete_wall
- plaster: peeling_painted_wall, painted_plaster_wall, worn_mossy_plasterwall
- brick: brick_wall_02, worn_brick_wall, mossy_brick, brick_wall_04
- metal: rusty_metal_02, rusty_metal_04, rusty_painted_metal, corrugated_iron, metal_plate
- wood: wood_floor_worn, brown_planks_05
- bark: bark_brown_01, bark_willow
- soil: forrest_ground_01, forest_ground_04, brown_mud_leaves_01, stony_dirt_path
- gravel: gravel_ground_01, gravel_road, sandy_gravel, rocky_gravel
- sand: coast_sand_01, sand_01, sand_02
- mud: brown_mud, brown_mud_dry, red_dirt_mud_01
- grass: withered_grass
- moss: mossy_rock
- litter: forest_leaves_02, forest_leaves_03, forest_leaves_04
- rock: rocks_ground_04
- tiles: concrete_tiles

ambientCG, `https://ambientcg.com/view?id=<id>`, CC0:

- Asphalt001, Concrete034, Plaster001, Wood066, Ground037, Gravel020, Ground048, Grass004, Moss001, Bark001, Rock035, Tiles074

- Poly Haven assets above — CC0 — https://polyhaven.com/license
- ambientCG assets above — CC0 — https://ambientcg.com/license

Модели CC0, которые заменяют коробки и старые низкополигональные деревья. Файлы лежат в `game/assets/cc0/` и в новых каталогах `game/assets/props/`.

Quaternius, Ultimate Nature, CC0, https://quaternius.com/packs/ultimatenature.html — `game/assets/cc0/quaternius/`:

- BirchTree_1, BirchTree_2, BirchTree_3, BirchTree_4, BirchTree_5, BirchTree_Dead_1, BirchTree_Dead_2
- PineTree_1, PineTree_2, PineTree_3, PineTree_4, PineTree_5
- CommonTree_1, CommonTree_2, CommonTree_3, CommonTree_Dead_1, Willow_1, Willow_2
- Bush_1, Bush_2, BushBerries_1, Plant_1, Plant_2, Plant_3, Plant_4, Plant_5
- Grass, Grass_2, Grass_Short, Flowers
- Rock_1, Rock_2, Rock_3, Rock_4, Rock_5, Rock_Moss_1, Rock_Moss_2
- TreeStump, TreeStump_Moss, WoodLog, WoodLog_Moss

Kenney, CC0. Атлас `colormap.png` вшит в те GLB, которым он нужен.

- Nature Kit, https://kenney.nl/assets/nature-kit — деревья, кусты, трава, брёвна, пни, камни, секции моста и заборы: tree_pineTallA, tree_pineTallC, tree_pineDefaultA, tree_pineRoundA, tree_pineSmallA, tree_oak, tree_default, tree_tall, tree_thin, plant_bush, plant_bushLarge, plant_bushDetailed, grass, grass_leafs, log, log_large, stump_round, stump_old, rock_largeA, rock_largeB, rock_smallA, bridge_wood, bridge_stone, bridge_side_wood, bridge_side_stone, fence_simple, fence_planks
- City Kit (Commercial), https://kenney.nl/assets/city-kit-commercial — корпуса зданий: building-a, building-d, building-h, building-k, low-detail-building-a, low-detail-building-c, low-detail-building-e, low-detail-building-wide-a
- City Kit (Industrial), https://kenney.nl/assets/city-kit-industrial — заводские объёмы: chimney-large, shipping-container-a, shipping-container-b, shipping-container-c, detail-tank, water-tower
- Survival Kit, https://kenney.nl/assets/survival-kit — стройка и фермы: barrel, box-large, fence-fortified, metal-panel, resource-planks, structure-metal, structure-metal-wall
- Car Kit, https://kenney.nl/assets/car-kit — низкополигональный футуристический гоночный автомобиль `race-future.glb` (кузов и четыре колеса отдельными узлами) для режима «Слежка». Автор Kenney, лицензия CC0. Файл: `game/assets/cc0/kenney/race-future.glb`.

Детская коляска в том же режиме собрана из простых боксов и цилиндров в `game/scripts/chase_vehicle.gd` (рама, корзина, козырёк, ручка, четыре колеса). Чужой геометрии в ней нет, внутри пусто.

Poly Haven, glTF 1K, CC0, `https://polyhaven.com/a/<slug>`:

- fern_02, shrub_03, plastic_crate_01, plastic_crate_02, cardboard_box_01, cement_bag, trashbag, can_rusted, plastic_bottle_gallon
- modular_industrial_pipes_01, concrete_road_barrier_02, ladder_sectioned_01, dry_branches_medium_01, tree_stump_01
- wooden_barrels_01, spray_paint_bottles, oil_tin, metal_trash_can, hand_truck, modular_electric_cables

Карточки травы `game/assets/textures/grass_atlas.png` нарисованы для этой игры (пять видов на одном атласе, альфа-вырез). Чужого растра в них нет.

У деревьев Quaternius нет развёртки. Ствол и крона красятся трипланарным шейдером по уже лежащим в репозитории текстурам 1K (кора/доски, лесная подстилка, штукатурка берёзы, гравий). Отдельной сетки арматуры нет: пучки труб стоят вместо неё.

Кривая стиков повторяет опубликованную формулу Betaflight `applyBetaflightRates` (RC Rate, Super Rate, Expo). Исходный код Betaflight в репозиторий не копировался.
