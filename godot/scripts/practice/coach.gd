extends RefCounted
## Cue selection uses the same signed measurement as the scorer.
## Values are simulation targets. No cue interprets real sea conditions.
const GUIDE := {
	"heading_change": {
		"label_en":"Heading change",
		"label_fr":"Variation du cap",
		"below_en":"Steer slightly farther to starboard.",
		"below_fr":"Tournez légèrement plus à tribord.",
		"above_en":"Steer slightly farther to port.",
		"above_fr":"Tournez légèrement plus à bâbord.",
		"missing_en":"Wait for a measured starting heading.",
		"missing_fr":"Attendez une mesure du cap initial.",
		"observe_en":"The starting heading is captured when the attempt begins.",
		"observe_fr":"Le cap initial est enregistré au début de l’essai.",
	},
	"course_error": {
		"label_en":"Distance from leg heading",
		"label_fr":"Écart au cap du tronçon",
		"below_en":"Increase your manual offset from the leg.",
		"below_fr":"Augmentez votre écart manuel par rapport au tronçon.",
		"above_en":"Move the helm back toward the leg course.",
		"above_fr":"Ramenez la barre vers le cap du tronçon.",
		"missing_en":"The route course or heading is unavailable.",
		"missing_fr":"Le cap du tronçon ou du bateau est indisponible.",
		"observe_en":"Either side of the leg can satisfy an absolute course error.",
		"observe_fr":"Un écart absolu peut se trouver de chaque côté du tronçon.",
	},
	"course_signed": {
		"label_en":"Signed leg offset",
		"label_fr":"Écart signé au tronçon",
		"below_en":"Increase the heading relative to the leg.",
		"below_fr":"Augmentez le cap par rapport au tronçon.",
		"above_en":"Decrease the heading relative to the leg.",
		"above_fr":"Diminuez le cap par rapport au tronçon.",
		"missing_en":"Wait for the route course and heading.",
		"missing_fr":"Attendez le cap du bateau et celui du tronçon.",
		"observe_en":"Port offsets are negative. Starboard offsets are positive.",
		"observe_fr":"Les écarts à bâbord sont négatifs et ceux à tribord positifs.",
	},
	"trim_error": {
		"label_en":"Manual sheet error",
		"label_fr":"Écart de l’écoute manuelle",
		"below_en":"Move the sheet a little farther from the target.",
		"below_fr":"Éloignez un peu l’écoute de la cible.",
		"above_en":"Bring the sheet angle closer to the target.",
		"above_fr":"Rapprochez l’angle de l’écoute de la cible.",
		"missing_en":"Use either sheet control to take manual trim.",
		"missing_fr":"Agissez sur l’écoute pour prendre le réglage manuel.",
		"observe_en":"The boom target can change as the relative wind changes.",
		"observe_fr":"La cible de la bôme peut évoluer avec le vent relatif.",
	},
	"sheet_delta": {
		"label_en":"Sheet minus target",
		"label_fr":"Écoute moins cible",
		"below_en":"Ease the sheet to increase the angle.",
		"below_fr":"Choquez l’écoute pour augmenter l’angle.",
		"above_en":"Sheet in to decrease the angle.",
		"above_fr":"Bordez pour diminuer l’angle.",
		"missing_en":"Take manual sheet control under a measured wind.",
		"missing_fr":"Réglez l’écoute manuellement sous un vent mesuré.",
		"observe_en":"The offset is positive when the boom is wider than the trim target.",
		"observe_fr":"L’écart est positif lorsque la bôme est plus ouverte que la cible.",
	},
	"wind_angle": {
		"label_en":"Absolute true wind angle",
		"label_fr":"Angle absolu du vent vrai",
		"below_en":"Turn away from the wind direction to open the angle.",
		"below_fr":"Écartez le cap du vent pour ouvrir l’angle.",
		"above_en":"Bring the heading toward the wind to close the angle.",
		"above_fr":"Rapprochez le cap du vent pour fermer l’angle.",
		"missing_en":"Choose a departure with a measured wind direction.",
		"missing_fr":"Choisissez un départ avec une direction du vent mesurée.",
		"observe_en":"Choose a departure and station where your helm can reach the band.",
		"observe_fr":"Choisissez un départ et un point où la barre permet d’atteindre la plage.",
	},
}

static func field(metric: String, key: String, language: String) -> String:
	var entry: Dictionary = GUIDE.get(metric,{})
	return str(entry.get(key+"_"+language,entry.get(key+"_en","")))

static func reaction(spec: Dictionary, value: float, language: String) -> String:
	var metric := str(spec.metric)
	if not is_finite(value):
		return field(metric,"missing",language)
	if value < float(spec.low):
		return field(metric,"below",language)
	if value > float(spec.high):
		return field(metric,"above",language)
	return "Maintenez ce réglage." if language=="fr" else "Hold this setting."

static func report(spec: Dictionary, run: Dictionary, language: String) -> PackedStringArray:
	var fr := language == "fr"
	var out := PackedStringArray()
	out.append(field(str(spec.metric),"label",language))
	var observed := float(run.get("valid",0))
	var elapsed := float(run.get("elapsed",0))
	if observed <= 0:
		out.append(field(str(spec.metric),"missing",language))
		return out
	var below := 0
	var above := 0
	for row in run.get("trace",[]):
		var raw: Variant = row.get("v")
		if raw == null: continue
		if float(raw) < float(spec.low): below += 1
		elif float(raw) > float(spec.high): above += 1
	if below > above:
		out.append(field(str(spec.metric),"below",language))
	elif above > below:
		out.append(field(str(spec.metric),"above",language))
	elif float(run.get("best_hold",0)) >= float(spec.hold):
		out.append("Objectif de maintien atteint." if fr else "Hold target reached.")
	else:
		out.append("Vérifiez les sorties de plage sur la chronologie." if fr else "Inspect departures from the band on the timeline.")
	out.append(("Temps dans la cible : %.0f %%" if fr else "Time inside target: %.0f %%") % (float(run.get("in_band",0))*100/observed))
	if elapsed > observed+0.5:
		out.append(("Temps sans mesure : %.1f s" if fr else "Time without a reading: %.1f s") % (elapsed-observed))
	return out
