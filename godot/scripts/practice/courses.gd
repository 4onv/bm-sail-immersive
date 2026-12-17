extends RefCounted
## Course progress advances only on a completed stage and persists per course.
const TRACKS: Array[Dictionary] = [
	{
		"id": "helm-basics",
		"en": "First helm watch",
		"fr": "Première prise de barre",
		"goal_en": "Learn both turning directions and finish on the leg course.",
		"goal_fr": "Virez dans les deux sens puis revenez au cap du tronçon.",
		"stages": [
			"port-turn",
			"starboard-turn",
			"centre",
		],
	},
	{
		"id": "offset",
		"en": "Parallel courses",
		"fr": "Caps parallèles",
		"goal_en": "Compare signed offsets either side of the leg.",
		"goal_fr": "Comparez les écarts signés de part et d’autre du tronçon.",
		"stages": [
			"port-hold",
			"centre",
			"starboard-hold",
		],
	},
	{
		"id": "precision",
		"en": "Heading capture",
		"fr": "Capture de cap",
		"goal_en": "Use a broad target first, then reduce the margin.",
		"goal_fr": "Visez une large plage puis réduisez la marge.",
		"stages": [
			"starboard-turn",
			"centre",
			"precision",
		],
	},
	{
		"id": "sheet",
		"en": "Sheet workshop",
		"fr": "Atelier de l’écoute",
		"goal_en": "Ease, sheet in, then recover the estimated trim target.",
		"goal_fr": "Choquez, bordez puis retrouvez le réglage estimé.",
		"stages": [
			"ease",
			"sheet-in",
			"manual-trim",
		],
	},
	{
		"id": "trim-turn",
		"en": "Trim through a turn",
		"fr": "Réglage en virage",
		"goal_en": "Change heading and reacquire the resulting trim target.",
		"goal_fr": "Changez de cap puis retrouvez la nouvelle cible.",
		"stages": [
			"manual-trim",
			"port-turn",
			"fine-trim",
		],
	},
	{
		"id": "beam",
		"en": "Wind on the beam",
		"fr": "Vent de travers",
		"goal_en": "Bring the relative wind abeam before setting the sheet.",
		"goal_fr": "Amenez le vent au travers avant de régler l’écoute.",
		"stages": [
			"beam",
			"manual-trim",
			"steady",
		],
	},
	{
		"id": "broad",
		"en": "Broad reach practice",
		"fr": "Exercice au largue",
		"goal_en": "Watch how a wider wind angle changes the boom target.",
		"goal_fr": "Observez la variation de cible à un angle de vent plus ouvert.",
		"stages": [
			"reach",
			"ease",
			"recenter-trim",
		],
	},
	{
		"id": "forward",
		"en": "Forward wind practice",
		"fr": "Vent sur l’avant",
		"goal_en": "Bring the wind forward and refine manual sheet control.",
		"goal_fr": "Amenez le vent sur l’avant puis affinez l’écoute.",
		"stages": [
			"low-angle",
			"manual-trim",
			"fine-trim",
		],
	},
	{
		"id": "recovery",
		"en": "Return to course",
		"fr": "Retour au cap",
		"goal_en": "Recover the route course after two manual offsets.",
		"goal_fr": "Retrouvez le cap après deux écarts manuels.",
		"stages": [
			"port-hold",
			"centre",
			"starboard-hold",
			"centre",
		],
	},
	{
		"id": "watch",
		"en": "Mixed helm watch",
		"fr": "Quart de barre mixte",
		"goal_en": "Alternate heading and trim work under one departure.",
		"goal_fr": "Alternez cap et réglage pendant le même départ.",
		"stages": [
			"steady",
			"ease",
			"precision",
			"manual-trim",
		],
	},
	{
		"id": "assessment",
		"en": "Cockpit check ride",
		"fr": "Parcours de contrôle",
		"goal_en": "Finish one sustained turn, trim and recovery in sequence.",
		"goal_fr": "Enchaînez un virage maintenu, un réglage et un retour au cap.",
		"stages": [
			"port-turn",
			"fine-trim",
			"centre",
		],
	},
]
var selection := 0
var enrolled := ""
var progress: Dictionary = {}
var graduated: Dictionary = {}
var storage_path := "user://cockpit_courses.cfg"

func load_local() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(storage_path) != OK:
		return
	for course in TRACKS:
		var id := str(course.id)
		progress[id] = clampi(int(cfg.get_value("stages",id,0)),0,course.stages.size())
		graduated[id] = maxi(0,int(cfg.get_value("completed",id,0)))

func save() -> bool:
	var cfg := ConfigFile.new()
	for id in progress:
		cfg.set_value("stages",id,progress[id])
	for id in graduated:
		cfg.set_value("completed",id,graduated[id])
	return cfg.save(storage_path) == OK

func active_course() -> Dictionary:
	return TRACKS[selection]

func next(direction: int) -> void:
	selection = posmod(selection+direction,TRACKS.size())

func stage() -> int:
	return int(progress.get(active_course().id,0))

func next_exercise() -> String:
	var course := active_course()
	var index := stage()
	if index >= course.stages.size():
		return ""
	return str(course.stages[index])

func enroll() -> String:
	var id := next_exercise()
	if not id.is_empty():
		enrolled = str(active_course().id)
	return id

func leave() -> void:
	enrolled = ""

func credit(id: String) -> bool:
	if enrolled.is_empty():
		return false
	for course in TRACKS:
		if course.id != enrolled:
			continue
		var index := int(progress.get(course.id,0))
		if index >= course.stages.size() or str(course.stages[index]) != id:
			return false
		progress[course.id] = index+1
		if index+1 == course.stages.size():
			graduated[course.id] = int(graduated.get(course.id,0))+1
		enrolled = ""
		return save()
	return false

func restart() -> bool:
	progress[active_course().id] = 0
	enrolled = ""
	return save()
