class_name ZombieEntrada
extends Resource                      # un "Resource" es un paquete de datos editable en el Inspector

@export var escena : PackedScene      # la escena del zombi (zombie.tscn, zombie_2.tscn...)
@export var peso : float = 1.0        # que tan frecuente es: mas alto = sale mas seguido
@export_range(1, 20) var oleada_minima : int = 1   # primera oleada en la que puede aparecer (1 = la primera)
