class_name ZombieMinero
extends Zombie
# Zombie minero: cava por debajo de las plantas normales y las atraviesa sin comerlas.
# Solo se detiene a comer las plantas que tengan bloquea_mineros = true (ej. la Biznaga).

# Transparencia del sprite mientras esta "bajo tierra"
const ALFA_BAJO_TIERRA := 0.45

var _bajo_tierra := false

@onready var detector : Area2D = $Detector
@onready var hitbox : Area2D = $Hitbox


# Lo usan las plantas que disparan para no gastar balas en un minero bajo tierra.
func esta_bajo_tierra() -> bool:
	return _bajo_tierra


# Sobrescriben los de zombie.gd (son los mismos nombres que conecta la escena).
func _on_detector_area_entered(area):
	_reevaluar_detector(area, null)

func _on_detector_area_exited(area):
	_reevaluar_detector(null, area)


func _reevaluar_detector(entra : Area2D, sale : Area2D) -> void:
	var areas : Array[Area2D] = detector.get_overlapping_areas()
	# Dentro de la propia señal, el area que entra puede no estar aun en la lista
	if entra != null and not areas.has(entra):
		areas.append(entra)

	var objetivo : PlantaBase = null   # planta que nos bloquea
	var cruzando := false              # hay alguna planta que podemos atravesar

	for area in areas:
		if area == sale or not is_instance_valid(area):
			continue
		var planta := area.get_parent() as PlantaBase
		if planta == null or planta.is_queued_for_deletion():
			continue
		if planta.bloquea_mineros:
			# Si ya estabamos comiendo una, seguimos con esa
			if objetivo == null or planta == planta_a_atacar:
				objetivo = planta
		else:
			cruzando = true

	if objetivo != null:
		# Nos bloquea una planta: salimos a la superficie y la comemos
		_poner_bajo_tierra(false)
		if estado_actual != COMER or planta_a_atacar != objetivo:
			planta_a_atacar = objetivo
			estado_actual = COMER
			atacar_planta()
	else:
		# Nada que comer: seguimos caminando (bajo tierra si estamos encima de una planta)
		planta_a_atacar = null
		estado_actual = CAMINAR
		atacar_planta_timer.stop()
		_poner_bajo_tierra(cruzando)


func _poner_bajo_tierra(valor : bool) -> void:
	if valor == _bajo_tierra:
		return
	_bajo_tierra = valor
	animacion.modulate.a = ALFA_BAJO_TIERRA if valor else 1.0
	# Bajo tierra las balas no lo golpean. Deferred: no se puede cambiar dentro de una señal de fisicas.
	hitbox.set_deferred("monitorable", not valor)
