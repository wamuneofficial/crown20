class_name MapData
extends Resource

@export var display_name: String = ""
@export var floor_color: Color = Color("6b6459")
## Карта из блоков, один знак - одна клетка. Все строки одной длины.
## Преграды: # камень, T дерево, H дом. Проходимо: . пол, ~ вода.
## B появление синих, R появление красных. Центр карты должен быть свободен.
@export_multiline var layout: String = ""
