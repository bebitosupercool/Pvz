class_name Mundo
extends Node2D

#Boton de pausa.
const MENU_OPCIONES = preload("res://Escenas/menu_opciones.tscn")
const ICONO_PAUSA = preload("res://assets/Boton_de_pausa.png")
const MENU_PRINCIPAL := "res://Escenas/Escenas.tscn"
# Menu de derrota precargado. Niv1 y Niv2 usan niv_1.gd (que hereda de Mundo),
# asi que los dos niveles lo tienen listo desde que cargan.
const MENU_PERDER = preload("res://Escenas/menu_perder.tscn")

var capa_pausa : CanvasLayer

# Ruta del nivel que sigue. Si esta vacia, es el ultimo nivel.
@export_file("*.tscn") var siguiente_nivel : String = ""

const ZOMBIE_ESCENA = preload("res://Framework/Clases/Zombies/zombie.tscn")
const RUTA_FUENTE = "res://assets/Font/PinyonScript-Regular.ttf"   # antes apuntaba a assets/fuentes/, que no existe

#Variuables del sistema de lluvia de pitayas
const SOL_ESCENA = preload("res://Framework/objetos/Sol.tscn")   # verifica la ruta: clic derecho en Sol.tscn > Copiar ruta

const LLUVIA_X_MIN := 330.0
const LLUVIA_X_MAX := 1020.0
const LLUVIA_Y_MIN := 150.0    # altura donde se queda el sol (centro visible)
const LLUVIA_Y_MAX := 520.0
const LLUVIA_Y_INICIO := -40.0 # un poco arriba de la pantalla
@export var lluvia_tiempo_min := 8.0
@export var lluvia_tiempo_max := 12.0
@export var lluvia_valor := 50

var timer_lluvia : Timer

var enemigos_abatidos : int = 0
var juego_terminado : bool = false
#Sistema de oleadas
@onready var barra_progreso : TextureProgressBar = $CanvasLayer/BarraProgreso
@onready var etiqueta_oleada : Label = $CanvasLayer/EtiquetaOleada
@export var oleada_actual : int = 0
@export var cantidad_de_oleadas : int = 5
@export var enemigos_por_oleada : Array[int] = [2]
@export var tiempo_de_oleadas : Array[float] = [10.0]
@export var zombies_posibles : Array[ZombieEntrada] = []
var timer_oleada : Timer

#sistema de enemigos
var enemigos_totales : int = 0
var enemigos_totales_de_oleada: int = 0
var enemigos_actuales : int = 0

@export var nodo_lineas : Node2D

#Sistema de horda: al llegar al porcentaje sale el aviso y desde ahi solo sale escena_horda
@export_group("Horda")
@export_range(0.0, 1.0) var porcentaje_horda : float = 0.7
# Zombis extra que salen de golpe al activarse la horda (ya cuentan en la barra desde el inicio)
@export var zombies_en_horda : int = 8
@export var escena_horda : PackedScene = preload("res://Framework/Clases/Zombies/zombie_2.tscn")
var horda_activa : bool = false

func inicializar_mundo():
	#Crear nuestro temporizador
	timer_oleada = Timer.new()
	timer_oleada.one_shot = true
	timer_oleada.wait_time = tiempo_de_oleadas[0]
	add_child(timer_oleada)

	#Conectar el temporizador con el inicio de cada oleada
	timer_oleada.timeout.connect(inicializar_oleada)
	timer_oleada.start()

	#Calcular enemigos totales
	for enemigos in enemigos_por_oleada:
		enemigos_totales += enemigos
	enemigos_totales += zombies_en_horda      # la horda tambien hay que matarla para ganar
	crear_barra_progreso()
	iniciar_lluvia_soles()
	crear_boton_pausa()
		
func inicializar_oleada():
	#Checar si hay nueva oleada
	if oleada_actual >= cantidad_de_oleadas:
		return

	#Verificar si existen la posicion del array
	if enemigos_por_oleada.size() < cantidad_de_oleadas or tiempo_de_oleadas.size() < cantidad_de_oleadas:
		return

	#Spawnear enemigos
	spawnear_enemigos(enemigos_por_oleada[oleada_actual], oleada_actual + 1)   # <-- ahora pasa el numero de oleada
	oleada_actual += 1

	#Hacer que espere a la siguiente oleada (solo si todavia hay)
	if oleada_actual < cantidad_de_oleadas:
		timer_oleada.wait_time = tiempo_de_oleadas[oleada_actual]
		timer_oleada.start()


func spawnear_enemigos(total : int, numero_oleada : int, espera_min := 0.5, espera_max := 2.0):
	var lineas := nodo_lineas.get_children()
	for i in total:
		var zombie = elegir_zombie(numero_oleada).instantiate()    # <-- antes: ZOMBIE_ESCENA.instantiate()
		get_tree().current_scene.add_child(zombie)
		zombie.global_position = lineas.pick_random().global_position
		enemigos_actuales += 1
		# false = el temporizador respeta la pausa (antes seguian saliendo zombis con el menu abierto)
		await get_tree().create_timer(randf_range(espera_min, espera_max), false).timeout


func enemigo_abatido():
	enemigos_actuales -= 1
	enemigos_abatidos += 1
	actualizar_progreso()           # <-- antes del if de ganar
	if enemigos_abatidos >= enemigos_totales:
		ganar()
		return
	revisar_horda()

func revisar_horda():
	if horda_activa:
		return
	var umbral := ceili(enemigos_totales * porcentaje_horda)
	# Los zombis de la horda aun no salen, asi que no se pueden contar para llegar al umbral
	umbral = mini(umbral, enemigos_totales - zombies_en_horda)
	if enemigos_abatidos >= umbral:
		activar_horda()

func activar_horda():
	horda_activa = true
	mostrar_aviso_horda()
	if zombies_en_horda > 0:
		spawnear_enemigos(zombies_en_horda, oleada_actual, 0.3, 1.0)

func mostrar_aviso_horda():
	var capa := CanvasLayer.new()
	capa.layer = 50                      # encima del HUD, debajo del menu de pausa (100)
	add_child(capa)

	var etiqueta := Label.new()
	etiqueta.text = "¡Viene una horda!"
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE   # no bloquear clics en el tablero
	if ResourceLoader.exists(RUTA_FUENTE):
		etiqueta.add_theme_font_override("font", load(RUTA_FUENTE))
	etiqueta.add_theme_font_size_override("font_size", 110)
	etiqueta.add_theme_color_override("font_color", Color(0.85, 0.12, 0.1))
	etiqueta.add_theme_color_override("font_outline_color", Color.BLACK)
	etiqueta.add_theme_constant_override("outline_size", 14)
	capa.add_child(etiqueta)
	etiqueta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Aparece, se queda un momento y se desvanece
	etiqueta.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(etiqueta, "modulate:a", 1.0, 0.4)
	tween.tween_interval(2.5)
	tween.tween_property(etiqueta, "modulate:a", 0.0, 0.6)
	tween.tween_callback(capa.queue_free)

func ganar():
	if siguiente_nivel != "":
		terminar_partida("¡Ganaste!", "Siguiente nivel", ir_a_siguiente_nivel)
	else:
		terminar_partida("¡Felicidades!", "Volver al menú", ir_al_menu)

func ir_al_menu():
	get_tree().paused = false            # si no, el menu carga congelado
	get_tree().change_scene_to_file(MENU_PRINCIPAL)
	
func perder():
	if juego_terminado:
		return
	juego_terminado = true

	# Capa propia para que el menu quede encima del HUD y siga funcionando en pausa
	var capa := CanvasLayer.new()
	capa.layer = 100
	capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(capa)
	capa.add_child(MENU_PERDER.instantiate())

	get_tree().paused = true

func terminar_partida(texto : String, texto_boton : String, accion : Callable):
	if juego_terminado:
		return
	juego_terminado = true
	mostrar_mensaje(texto, texto_boton, accion)
	get_tree().paused = true

func mostrar_mensaje(texto : String, texto_boton : String, accion : Callable):
	var capa := CanvasLayer.new()
	capa.process_mode = Node.PROCESS_MODE_ALWAYS   # sigue activo con el juego en pausa
	add_child(capa)

	var centro := CenterContainer.new()
	capa.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 30)
	centro.add_child(columna)

	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ResourceLoader.exists(RUTA_FUENTE):
		etiqueta.add_theme_font_override("font", load(RUTA_FUENTE))
	etiqueta.add_theme_font_size_override("font_size", 130)
	etiqueta.add_theme_color_override("font_color", Color(0.96, 0.9, 0.72))
	etiqueta.add_theme_color_override("font_outline_color", Color.BLACK)
	etiqueta.add_theme_constant_override("outline_size", 14)
	columna.add_child(etiqueta)

	var boton := Button.new()
	boton.text = texto_boton
	boton.add_theme_font_size_override("font_size", 36)
	boton.custom_minimum_size = Vector2(280, 70)
	boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boton.pressed.connect(accion)        # antes era boton.pressed.connect(reiniciar)
	columna.add_child(boton)
	
func ir_a_siguiente_nivel():
	get_tree().paused = false            # si no, el nivel nuevo nace en pausa
	get_tree().change_scene_to_file(siguiente_nivel)
func reiniciar():
	get_tree().paused = false          # si no, la escena nueva nace en pausa
	get_tree().reload_current_scene()

func crear_barra_progreso():
	barra_progreso.max_value = 100
	barra_progreso.value = 0
	etiqueta_oleada.text = "Progreso: 0%"

func actualizar_progreso():
	if enemigos_totales <= 0:
		return
	var porcentaje : float = float(enemigos_abatidos) / float(enemigos_totales)   # de 0.0 a 1.0
	# El verde empieza al 5% de la imagen, asi que arrancamos ahi para que se note desde el primer zombie
	barra_progreso.value = lerp(5.0, 100.0, porcentaje)
	etiqueta_oleada.text = "Progreso: %d%%" % int(porcentaje * 100.0)
	
func iniciar_lluvia_soles():
	timer_lluvia = Timer.new()
	timer_lluvia.one_shot = true             
	add_child(timer_lluvia)                  
	timer_lluvia.timeout.connect(_caer_sol)
	timer_lluvia.start(5.0)                 

func _caer_sol():
	var sol : Sol = SOL_ESCENA.instantiate()
	sol.cae_del_cielo = true
	sol.cantidad_soles = lluvia_valor

	var desfase : Vector2 = sol.get_node("AnimatedSprite2D").position * sol.scale

	var x_visible := randf_range(LLUVIA_X_MIN, LLUVIA_X_MAX)
	var y_visible := randf_range(LLUVIA_Y_MIN, LLUVIA_Y_MAX)

	sol.position = Vector2(x_visible, LLUVIA_Y_INICIO) - desfase
	sol.destino_y = y_visible - desfase.y

	add_child(sol)  

	# reprogramar el siguiente con tiempo aleatorio
	timer_lluvia.start(randf_range(lluvia_tiempo_min, lluvia_tiempo_max))

#Creacion del boton pausa
func crear_boton_pausa():
	var boton := TextureButton.new()
	boton.texture_normal = ICONO_PAUSA
	boton.ignore_texture_size = true
	boton.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	boton.focus_mode = Control.FOCUS_NONE    

	# Anclado a la esquina superior derecha: se queda ahi aunque cambie la resolucion
	boton.anchor_left = 1.0
	boton.anchor_right = 1.0
	boton.anchor_top = 0.0
	boton.anchor_bottom = 0.0
	boton.offset_left = -72    
	boton.offset_right = -20
	boton.offset_top = 15
	boton.offset_bottom = 63   

	boton.pressed.connect(pausar)
	$CanvasLayer.add_child(boton)

func pausar():
	# No abrir si ya termino la partida o si el menu ya esta abierto
	if juego_terminado or capa_pausa != null:
		return
	capa_pausa = CanvasLayer.new()
	capa_pausa.layer = 100
	capa_pausa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(capa_pausa)

	var menu := MENU_OPCIONES.instantiate()
	capa_pausa.add_child(menu)
	menu.tree_exited.connect(reanudar)

	get_tree().paused = true

func reanudar():
	if not is_inside_tree():     
		return
	get_tree().paused = false
	if capa_pausa != null:
		capa_pausa.queue_free()
		capa_pausa = null

func elegir_zombie(numero_oleada : int) -> PackedScene:
	# Durante la horda solo sale el zombie de la horda (zombie_2)
	if horda_activa and escena_horda != null:
		return escena_horda

	# 1) Quedarnos solo con los zombis validos y que ya pueden salir en esta oleada
	var candidatos : Array[ZombieEntrada] = []
	var peso_total := 0.0
	for entrada in zombies_posibles:
		if entrada == null or entrada.escena == null:
			continue                                   # entrada vacia: se ignora
		if numero_oleada < entrada.oleada_minima:
			continue                                   # todavia no le toca salir
		candidatos.append(entrada)
		peso_total += entrada.peso

	# 2) Si no hay ninguno configurado, sale el zombi normal de siempre
	if candidatos.is_empty():
		return ZOMBIE_ESCENA

	# 3) Sorteo ponderado: la tirada cae en el tramo de un zombi
	var tirada := randf() * peso_total
	var acumulado := 0.0
	for entrada in candidatos:
		acumulado += entrada.peso
		if tirada < acumulado:
			return entrada.escena
	return candidatos.back().escena                    # red de seguridad
