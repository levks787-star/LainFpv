# Credits

Меши квадрокоптера, тестовая карта, деревья, кусты, банки, бутылки, леса и небо собраны из примитивов Godot и `ProceduralSkyMaterial`. Плёнка, дрожание кадра и аналоговая картинка — свои шейдеры. Звуки моторов, ветра, гула, листвы, скрипа и щелчков синтезируются в `game/scripts/synth.gd` (детерминированный шум, 22050 Гц, 16 бит, моно). Сторонних моделей, текстур, HDRI и сэмплов нет.

- Godot Engine 4.8 — MIT License — https://godotengine.org/
- godot-cpp 10.0.1 — MIT License — https://github.com/godotengine/godot-cpp

Кривая стиков повторяет опубликованную формулу Betaflight `applyBetaflightRates` (RC Rate, Super Rate, Expo). Исходный код Betaflight в репозиторий не копировался.
