extends Node
## Global game state: money, garage, rider settings (FTP, weight, difficulty, rivals), physics helpers, save/load (the input map lives in controls.gd).

signal toast(text: String, color: Color)
signal feed(text: String, color: Color)
signal rival_say(rival: int, text: String)
## A racer speaking, for the message box with their face (Hud): `face` names their art/face_<face>.png, `mood` one of
## FACE_MOODS.
signal racer_says(face: String, who: String, text: String, mood: String, color: Color)
## The expressions on a face sheet, in order; each is two frames, mouth shut then open (talking).
const FACE_MOODS := ["happy", "smug", "annoyed", "shocked"]
signal money_changed

const RIDER_MASS := 75.0
const GRAVITY := 9.81
const AIR_RHO := 1.2
const SAVE_PATH := "user://pizza_city_save.json"
const SLOGAN := "Pizza pays the bills, cycling is life"
const LB_PER_KG := 2.20462

## The share of YOUR W/kg (FTP / weight from the menu, at their own weight) rivals ride at, in town and in races alike ("share").
## Their bikes don't change with it (see RIVAL_BIKE).
const DIFFICULTIES := {
	"easy": {"label": "Easy", "share": 0.5, "blurb": "Rivals ride at about 50% of your W/kg. Relaxed spins and big tips."},
	"medium": {"label": "Medium", "share": 0.65, "blurb": "Rivals ride at about 65% of your W/kg. Push a bit and you'll win."},
	"hard": {"label": "Hard", "share": 0.8, "blurb": "Rivals ride at about 80% of your W/kg. Good luck."},
	"ludicrous": {"label": "Ludicrous", "share": 1.0, "blurb": "Rivals ride at 100% of your W/kg. Bring snacks."},
}
const DIFF_ORDER := ["easy", "medium", "hard", "ludicrous"]

## The reigning Tour de Crankmore champion. About once an hour of riding in town he's announced as visiting
## (City._update_champion); get to Race HQ within CHAMPION_WAIT and you can race him and the rivals. He rides 10%
## harder than the strongest of them (Race._build_riders). Art: bike_max.png / bike_max_fall.png.
const CHAMPION := {"name": "Maillot Max", "short": "Max", "color": Color(1.0, 0.86, 0.1), "ftp": 280.0, "speed": 4.4, "attack": 0.6,
	"sig": ["The yellow jersey doesn't wear itself.", "I've won this town's tour three times. Keep up.", "Is that a pizza bike? Adorable.",
		"Allez! Oh wait, that's what my fans shout at ME.", "I trained on this mountain before you had training wheels.",
		"My shaved legs are worth more than your bike.", "I have a domestique for my domestique.",
		"Autographs after the race. Cash only.", "I don't race. I parade, quickly."],
	"lines": {
		"race_start": ["Line up behind me, {n}. That's where you'll be all day.", "My warm-up was harder than your career, {n}.",
			"Try to keep me in sight, {n}. It's a long way down."],
		"race_pass_player": ["Bonjour and au revoir, {n}!", "That breeze was me. You're welcome.", "Smile, {n}! You're in my highlight reel. Briefly."],
		"race_player_pass": ["Hmph. I'm letting you lead for the cameras.", "Nobody passes Maillot Max! ...Who are you?", "Enjoy it, {n}. I'm just admiring the scenery."],
		"race_win_rival": ["Another win. I'm running out of shelf space.", "Merci, merci. Hold your applause. Actually, don't.",
			"Go deliver some pizzas, {n}. Leave the racing to me."],
		"race_lose_player": ["Beaten by a pizza courier. My agent will hear about this.", "Take the bike, {n}. You've earned it. I hate it, but you have.",
			"Fine. You're fast. I'm still prettier."],
		"race_win_player": ["Beaten by a pizza courier. My agent will hear about this.", "Fine. You're fast. I'm still prettier."],
	}}
const CHAMPION_EVERY := [2700.0, 4500.0]   # seconds of riding in town between his visits
const CHAMPION_WAIT := 300.0               # seconds you have to get to Race HQ once he's announced
const CHAMPION_EDGE := 1.1                 # how much harder he rides than the strongest rival
const CHAMPION_BONUS := 500                # cash for finishing ahead of him (and his bike, CHAMPION_BIKE)
## Yellow Jersey Yolanda, three-time winner of the Tour de French Bread. Like Maillot Max she's announced about once an
## hour of riding in town (City._update_yolanda) and waits CHAMPION_WAIT at Race HQ, rides CHAMPION_EDGE harder than the
## strongest rival, and finishing ahead of her pays her "bonus"; but she only races the road race (Race course
## "road"); beat her and she hands over her tri bike, the Baguette Blade (TRI_BIKE). Art: bike_yolanda.png / bike_yolanda_fall.png, face_yolanda.png.
const YOLANDA := {"name": "Yellow Jersey Yolanda", "short": "Yolanda", "color": Color(1.0, 0.72, 0.18), "ftp": 268.0, "speed": 4.3, "attack": 0.7,
	"title": "three-time winner of the Tour de French Bread", "bonus": 500, "course": "Baguette Boulevard",
	"sig": ["Three Tours de French Bread. Ask me about the baguette stage.", "I've eaten tougher climbs than this for breakfast. With butter.",
		"Stay on my wheel if you can, {n}. Nobody can.", "This jersey is yellow because I keep winning in it.",
		"Rise and shine, {n}. Like good dough.",
		"I carb-load on baguettes. Nine a day.", "My legs are like sourdough: tough, and they rise to the occasion.", "Knead for speed, {n}."],
	"lines": {
		"race_start": ["Five kilometres of tarmac. I'll see you at the top, {n}. Probably from the podium.", "Bread is proved in the oven. Riders are proved on the climbs.",
			"Ready, {n}? I've been ready since the Tour de French Bread.", "Hope your legs are proofed, {n}. Mine are golden.", "Let's see what you're made of, {n}. Flour and water, I'd guess."],
		"race_pass_player": ["Coming through, {n}! Mind the crumbs.", "That's how we climb in the Tour de French Bread!", "Don't look so crusty, {n}. Grab my wheel!", "Croissant you see me? I'm going past!", "You're toast, {n}. Lightly buttered."],
		"race_player_pass": ["Ooh, {n}! Now we've got a bake-off!", "Enjoy the view up front. It won't last.", "Well, butter my baguette!", "You've got a rising star in those legs, {n}!", "Oh, la la! Somebody's been eating their wholegrain!"],
		"race_win_rival": ["Another day, another yellow jersey.", "Good ride, {n}. Come back when you've risen a little more.", "Fresh out of the oven: me, first.", "Crumbs for second, {n}. Enjoy.", "That's how you bake a winner. Takes years. You'll get there."],
		"race_lose_player": ["Beaten on my own boulevard? {n}, you're the real deal.", "Well done, {n}. That's a ride they'll write about in the bakeries.",
			"I'm toast. Golden-brown, well-earned toast."],
		"race_win_player": ["Beaten on my own boulevard? {n}, you're the real deal.", "Respect, {n}. Next time I'm bringing the sourdough legs."],
	}}
## Thunder Thighs McGee, who rides the Velodoughm (Race course "velo"): one lap, just you and him. He puts out THUNDER_PACE
## of your FTP on his own bike (RIVAL_BIKE, like everyone else) at his own weight (THUNDER_MASS), so only your FTP sets his speed: a
## better bike or a lighter you makes you faster, not him (see thunder_speed, thunder_watts). Art:
## bike_mcgee.png / bike_mcgee_fall.png, face_mcgee.png. "lines": what he says for each Talk category ("sig" otherwise).
const THUNDER := {"name": "Thunder Thighs McGee", "short": "McGee", "color": Color(0.95, 0.22, 0.2), "attack": 0.0,
	"sig": ["These quads have their own postcode.", "I don't skip leg day. Leg day skips everything else.", "Do you even squat, bro?",
		"My thighs have thighs.", "I warm up by leg-pressing the Zamboni.",
		"I've split three pairs of shorts today. It's not even noon.", "My quads need their own seat on the plane.",
		"I squat the Velodoughm on my rest days.", "Calves? I've got full-grown cows."],
	"lines": {
		"race_start": ["One lap. One chance. One pair of LEGENDARY THIGHS.", "Hope you ate your pasta, {n}. All of it.",
			"Feel that rumble? That's my quads warming up.", "750 metres of pain, {n}. Mostly yours.", "My thighs are clapping for me already, {n}.", "I had twelve eggs for breakfast. Raw. With the shells."],
		"race_pass_player": ["THUNDER COMING THROUGH!", "Hear that, {n}? That's thunder. From my THIGHS.", "Out of the sprinter's lane, small legs!",
			"Was that a breeze? No, that was me.", "Feel the THUNDER, {n}!", "My thighs just lapped your thighs!"],
		"race_player_pass": ["WHAT?! Who taught those little legs to do that?", "Impossible! I did 900 squats this morning!",
			"Enjoy it, {n}. The thunder always comes back.", "Hey! My calves weren't ready!", "That's ILLEGAL! Probably! I didn't read the rules!", "Somebody check {n} for hidden quads!"],
		"race_win_rival": ["THUNDER THIGHS WINS AGAIN! Flex for the crowd!", "Go home and do some lunges, {n}.",
			"The Velodoughm belongs to the THIGHS!", "Now if you'll excuse me, I have to flex in a mirror.", "Thighs: one. Everybody else: zero."],
		"race_lose_player": ["Beaten? By THOSE legs? I need a protein shake. A big one.", "Respect, {n}. You've got thunder too.",
			"My quads... they've never felt this way before."],
		"race_win_player": ["Beaten? By THOSE legs? I need a protein shake. A big one.", "Respect, {n}. You've got thunder too."],
	}}
const THUNDER_PACE := 1.5    # his watts, as a share of YOUR FTP
const THUNDER_MASS := 75.0   # kg
const MAX_RIVALS := 8

## Each bike: physics ("mass" kg, "cda", "crr", "gravel" drag factor, "turn" handling), "hp", the shop's "blurb", and
## "good" / "bad": what it's good and bad at, in a line each (the bike shop, My bikes, and the website). Its picture in
## the shop is art/shop_bike_<art>.png.
var bikes: Array = [
	{"name": "Rusty Trash Bike", "art": "rusty", "price": 0, "mass": 11.8, "cda": 0.384, "crr": 0.0084, "hp": 60.0, "gravel": 0.73, "turn": 0.85,
		"color": Color(0.6, 0.45, 0.3), "blurb": "Found behind a dumpster. Squeaks in three keys.",
		"good": "Free, and the mechanic fixes it for nothing. It can't be destroyed: you just tape it back together.",
		"bad": "The heaviest, slowest and wobbliest bike in town. Thunder Thighs McGee won't race you on it."},
	{"name": "Garage Sale Commuter", "art": "commuter", "price": 250, "mass": 9.7, "cda": 0.352, "crr": 0.0066, "hp": 85.0, "gravel": 0.73, "turn": 0.95,
		"color": Color(0.25, 0.65, 0.9), "blurb": "Comes with a bell and a mysterious stain.",
		"good": "Cheap, and a big step up from the trash bike.",
		"bad": "Still heavy, upright and draggy. Not much of a racer."},
	{"name": "Gravel Grinder", "art": "gravel", "price": 3000, "mass": 8.3, "cda": 0.32, "crr": 0.0056, "hp": 110.0, "gravel": 0.43, "turn": 1.05,
		"color": Color(0.35, 0.75, 0.35), "blurb": "Eats curbs for breakfast.",
		"good": "The best bike on gravel by far, so the mountain races are its home.",
		"bad": "Heavier than the race bikes, and on tarmac only as quick as the rivals' bikes."},
	{"name": "Carbon Crit Machine", "art": "carbon", "price": 2600, "mass": 7.2, "cda": 0.293, "crr": 0.0047, "hp": 130.0, "gravel": 0.68, "turn": 1.15,
		"color": Color(0.85, 0.2, 0.3), "blurb": "Light as a thin crust. Costs like a stuffed one.",
		"good": "Light, slippery and sharp in the corners. Quick round town and in the Crusty Crit.",
		"bad": "Only so-so on gravel, and the Golden Pepperoni Pro beats it everywhere."},
	{"name": "Golden Pepperoni Pro", "art": "golden", "price": 7500, "mass": 6.6, "cda": 0.275, "crr": 0.0043, "hp": 150.0, "gravel": 0.55, "turn": 1.25,
		"color": Color(1.0, 0.8, 0.15), "blurb": "Legendary. Smells faintly of mozzarella.",
		"good": "The fastest bike you can buy, and the toughest. Great everywhere.",
		"bad": "Pricey. The Gravel Grinder is still better in the dirt."},
	# "fixed": one gear (Trainer.FIXED_GEAR), no shifting and no brakes
	{"name": "Fixie", "art": "fixie", "price": 2000, "mass": 7.5, "cda": 0.311, "crr": 0.0052, "hp": 95.0, "gravel": 0.77, "turn": 1.1, "fixed": true,
		"color": Color(0.95, 0.3, 0.75), "blurb": "Completely impractical, but utterly awesome.",
		"good": "Light and quick on the flat: made for the Velodoughm and the Crusty Crit.",
		"bad": "One gear and no brakes: a grind up the mountain, and the worst bike on gravel."},
	# "gift": not for sale; Santa drops it on a winter night (see TownHappenings "santa")
	{"name": "Hoofy Bike", "art": "hoofy", "price": 0, "gift": true, "mass": 11.1, "cda": 0.371, "crr": 0.0077, "hp": 70.0, "gravel": 0.71, "turn": 0.9,
		"color": Color(0.85, 0.15, 0.2), "blurb": "A present from Santa: bells on the bars, antlers on the stem. Jingles over every bump.",
		"good": "Free, festive, and it jingles. Sturdier than the trash bike.",
		"bad": "Nearly as heavy and slow as the trash bike."},
	# "gift": not for sale; yours for beating the Tour de Crankmore champion (see Race._end_race)
	{"name": "Champion's Bike", "art": "champion", "price": 0, "gift": true, "mass": 6.5, "cda": 0.27, "crr": 0.0045, "hp": 160.0, "gravel": 0.5, "turn": 1.25,
		"color": Color(1.0, 0.86, 0.1), "blurb": "Maillot Max's own yellow race bike, handed over after you beat him. Signed on the top tube.",
		"good": "The lightest and toughest bike in the game, and great on every course.",
		"bad": "There's only one: you have to beat Maillot Max to get it."},
	# "gift": not for sale; yours for beating Yellow Jersey Yolanda on Baguette Boulevard (see Race._end_race). A tri bike
	# with aero bars: the most aero bike there is, so the fastest on tarmac, but poor on gravel and twitchy in the corners
	{"name": "Baguette Blade", "art": "tri", "price": 0, "gift": true, "mass": 7.6, "cda": 0.25, "crr": 0.0042, "hp": 120.0, "gravel": 0.95, "turn": 0.95,
		"color": Color(1.0, 0.72, 0.18), "blurb": "Yellow Jersey Yolanda's tri bike, aero bars and all. Long, pointy and golden, like the best baguette.",
		"good": "The most aero bike in the game: the fastest on tarmac, in town, the Crusty Crit and Baguette Boulevard.",
		"bad": "Hates gravel, twitchy in the corners, and the only way to get it is to beat Yolanda."},
	# the middle of the shop, between the Commuter and the race bikes (new bikes go on the end: saves store them by place)
	{"name": "Stuffed Crust Hybrid", "art": "hybrid", "price": 700, "mass": 9.2, "cda": 0.342, "crr": 0.0062, "hp": 95.0, "gravel": 0.62, "turn": 1.0,
		"color": Color(0.2, 0.7, 0.65), "blurb": "Flat bars, mudguards and a saddle that forgives. Fits a pizza box on the rack.",
		"good": "A comfortable step up from the Commuter, and not bad on gravel for the money.",
		"bad": "Still upright and heavy: the race bikes leave it behind on tarmac."},
	{"name": "Cheesy Cyclocross", "art": "cross", "price": 1400, "mass": 8.6, "cda": 0.33, "crr": 0.0057, "hp": 105.0, "gravel": 0.47, "turn": 1.1,
		"color": Color(0.95, 0.5, 0.1), "blurb": "Knobbly tyres, drop bars and a coating of mud. Built for the muddy bits.",
		"good": "Nearly as good on gravel as the Gravel Grinder, at less than half the price.",
		"bad": "Slower than the road bikes on tarmac, and the Crusty Crit is no place for it."},
	{"name": "Alloy Anchovy", "art": "alloy", "price": 1900, "mass": 8.0, "cda": 0.308, "crr": 0.0052, "hp": 115.0, "gravel": 0.7, "turn": 1.1,
		"color": Color(0.35, 0.5, 0.85), "blurb": "A salty aluminium road bike. Not carbon, but it doesn't care.",
		"good": "Quick and sharp on tarmac for a lot less than the Carbon Crit Machine.",
		"bad": "A little heavier than the carbon bikes, and no good in the dirt."},
	{"name": "Classic Steel Crust", "art": "steel", "price": 1100, "mass": 9.0, "cda": 0.322, "crr": 0.0054, "hp": 140.0, "gravel": 0.6, "turn": 1.05,
		"color": Color(0.93, 0.88, 0.72), "blurb": "A cream steel road bike with a chrome fork and a leather saddle. Older than most of the jokes in this town.",
		"good": "Tough as old boots: its 140 HP shrugs off crashes that wreck lighter bikes. Smooth and decent on gravel too.",
		"bad": "Heavy for a road bike, and nobody ever called it aero."},
]
const HOOFY := 6   # the Hoofy Bike's place in `bikes`
const CHAMPION_BIKE := 7   # the Champion's Bike's place in `bikes`
const TRI_BIKE := 8   # the Baguette Blade's place in `bikes`: Yellow Jersey Yolanda's prize

## Extra rolling resistance on Mt. Crankmore gravel, scaled by each bike's "gravel" factor.
const GRAVEL_EXTRA_CRR := 0.014
const VELO_CRR := 0.002      # the Velodoughm's wooden boards: track tyres on smooth wood roll almost for free, any bike
const KNOCK_DAMAGE := 5.0   # bike HP you lose when a rival knocks you off (Pizza Frisbee, breadstick power), in town or a race

const START_MONEY := 100
var money := START_MONEY
var owned: Array = [0]
var hp := {0: 60.0}
var equipped := 0
var deliveries := 0
var race_wins := 0
var player_name := "Rookie"
const RIDERS := {"boy": {"label": "Rookie Boy", "sheet": "rookie_boy"}, "girl": {"label": "Rookie Girl", "sheet": "rookie_girl"}}
var rider := "boy"            # which Rookie you ride as: "boy" or "girl" (picked in the rider setup)

# rider settings
var ftp := 200.0              # watts
var weight_kg := 75.0
var units := "kg"             # "kg" or "lbs" (display only; weight is stored in kg)
var difficulty := "medium"
var rival_count := 3
var rival_order: Array = []    # roster short names in this game's lineup order; the first rival_count ride (shuffled by New game)
var setup_done := false       # the rider has seen the setup screen at least once


func _ready() -> void:
	load_game()
	_dev_money()


## Dev helper: PIZZA_MONEY=<dollars> sets your money when the game starts (whatever the save says) and for a New game,
## so you can buy bikes and enter races without riding for it. Saved like any other money unless PIZZA_NO_SAVE is set.
func _dev_money() -> void:
	if OS.has_environment("PIZZA_MONEY"):
		money = maxi(0, OS.get_environment("PIZZA_MONEY").to_int())
		money_changed.emit()
	if OS.has_environment("PIZZA_BIKE"):   # (and PIZZA_BIKE=<place in the list> puts you on that bike)
		var i := clampi(OS.get_environment("PIZZA_BIKE").to_int(), 0, bikes.size() - 1)
		if not owned.has(i):
			owned.append(i)
		hp[i] = bikes[i]["hp"]
		equipped = i


# ---- bikes -------------------------------------------------------------

func bike() -> Dictionary:
	return bikes[equipped]


func bike_hp() -> float:
	return hp.get(equipped, 0.0)


## The share of its HP a bike has left: the one you're riding, or bike `i`.
func hp_ratio(i: int = -1) -> float:
	if i < 0:
		i = equipped
	return clampf(hp.get(i, 0.0) / float(bikes[i]["hp"]), 0.0, 1.0)


## Whether any bike in the garage is fit to race (more than 10% HP left).
func can_race() -> bool:
	return owned.any(func(i): return hp_ratio(i) > 0.1)


## Returns true if the bike was destroyed by this damage.
func damage_bike(amount: float) -> bool:
	hp[equipped] = maxf(0.0, bike_hp() - amount)
	if bike_hp() > 0.0:
		return false
	if equipped == 0:
		hp[0] = bikes[0]["hp"]
		toast.emit("Your trash bike exploded into parts... then you duct-taped it back together.", Color.ORANGE)
		return true
	var lost: String = bike()["name"]
	owned.erase(equipped)
	hp.erase(equipped)
	equipped = 0
	hp[0] = bikes[0]["hp"]
	toast.emit("%s is DESTROYED. Back on the trash bike." % lost, Color.RED)
	save_game()
	return true


func buy_bike(i: int) -> bool:
	var price: int = bikes[i]["price"]
	if money < price or owned.has(i):
		return false
	add_money(-price)
	owned.append(i)
	hp[i] = bikes[i]["hp"]
	equipped = i
	Sfx.play("cash")
	save_game()
	return true


## A bike given for free (Santa's present): yours, fresh, and ridden away. False if you already have it.
func give_bike(i: int) -> bool:
	if owned.has(i):
		return false
	owned.append(i)
	hp[i] = bikes[i]["hp"]
	equipped = i
	save_game()
	return true


const REPAIR_MIN := 200    # the bike shop's charge for the smallest repair
const REPAIR_MAX := 1500   # ...rising with the share of HP missing, to this for a wreck

## The mechanic at Spokes & Stuff takes one look at you on the Rusty Trash Bike and fixes it for nothing.
const MECHANIC_PITY := ["Oh, you poor thing. You look like you need help. This one's on the house.",
	"Yikes. Did a truck do this? Or a bear? Don't answer. No charge.",
	"Kid, you look like you need help more than the bike does. Free. Go eat something.",
	"I've seen pizzas in better shape. Put your wallet away, it's on me.",
	"You look like you need a hug. I don't do hugs. I do free repairs."]


## What the mechanic finds wrong with the bike, by how bad the damage is: a small job (a chain, a seat), a medium one
## (a derailleur, pedals) or a huge one (a frame, wheels). "says" is the diagnosis, "done" the line after the repair.
const REPAIR_JOBS := {
	"small": [
		{"part": "new chain", "says": "Your chain's so rusty it squeaks in Morse code. I think it's spelling 'help'.", "done": "New chain. It's stopped calling for help."},
		{"part": "new seat", "says": "Your saddle's split right down the middle. No wonder you ride standing up.", "done": "New seat. Your bum's going to send me a thank-you card."},
		{"part": "new brake pads", "says": "Brake pads are worn to the metal. You've been stopping on hope and sparks.", "done": "New pads. Now you stop with brakes, like a grown-up."},
		{"part": "new inner tube", "says": "This tube has more patches than a pirate convention.", "done": "New tube. The patches have retired with full honours."},
		{"part": "new bar tape", "says": "Your bar tape's unravelling like a mummy at the beach.", "done": "Fresh bar tape. Grippy as a cat on a curtain."},
		{"part": "new bell", "says": "Your bell goes 'clunk'. Bells should never go 'clunk'.", "done": "New bell. Ding ding, baby."},
	],
	"medium": [
		{"part": "new derailleur", "says": "Your derailleur's pointing at the ground. It's not a compass, it's meant to change gears.", "done": "New derailleur. Shifts like butter. Expensive butter."},
		{"part": "new pedals", "says": "One pedal's bent and the other one is just... gone. Were you pedalling with your feelings?", "done": "New pedals. Both of them. Matching, even!"},
		{"part": "new handlebars", "says": "Your handlebars are bent into a smile. At least something round here is happy.", "done": "Straight bars. The smile's gone, but so is the wobble."},
		{"part": "new cranks", "says": "Your crank arm's bent like a banana. Very healthy. Very unrideable.", "done": "New cranks. The banana's in the bin."},
		{"part": "new fork", "says": "Your fork's bent. Not the eating kind. Although... you could eat soup with it now.", "done": "New fork. Please don't use it for soup."},
		{"part": "new brake levers", "says": "Your brake lever snapped clean off. How have you been stopping? Don't say feet.", "done": "New levers. Your shoes can finally rest."},
	],
	"huge": [
		{"part": "new frame", "says": "Your frame's cracked in three places. It's less of a bike and more of a suggestion.", "done": "New frame. Technically that's a new bike with your old bell on it."},
		{"part": "new wheels", "says": "Your wheels are tacos. Both of them. I'm hungry and horrified at the same time.", "done": "New wheels. Round ones! Like the inventor intended."},
		{"part": "new frame AND wheels", "says": "I've seen car crashes with more bike left in them. I'm keeping the bell as a souvenir.", "done": "Rebuilt from the bell up. Well, I kept the bell. New one's on there."},
		{"part": "new frame", "says": "Your frame's bent into a perfect 'L'. Even the L looks disappointed.", "done": "New frame. Straight lines, like nature intended. Nature doesn't do straight lines. You get it."},
		{"part": "new front end", "says": "The front wheel's folded in half and the fork's in a different postcode.", "done": "New wheel, new fork. Found the old fork, by the way. It was in a tree."},
	],
}


## How big a job the repair is, by the share of HP missing: "small", "medium" or "huge".
func repair_tier() -> String:
	var missing := clampf(1.0 - bike_hp() / float(bike()["hp"]), 0.0, 1.0)
	return "small" if missing < 0.34 else ("medium" if missing < 0.67 else "huge")


## Whether the bike is short of full HP.
func needs_repair() -> bool:
	return bike_hp() < float(bike()["hp"]) - 0.01


## What the bike shop charges to put the bike back to full HP: nothing for the Rusty Trash Bike (the mechanic feels
## sorry for you), else REPAIR_MIN rising with the share of HP missing to REPAIR_MAX.
func repair_cost() -> int:
	if equipped == 0 or not needs_repair():
		return 0
	var missing := clampf(1.0 - bike_hp() / float(bike()["hp"]), 0.0, 1.0)
	return int(roundf(lerpf(REPAIR_MIN, REPAIR_MAX, missing) / 5.0) * 5.0)


## Puts the bike back to full HP for repair_cost(). False when it didn't need it or you can't pay.
func repair() -> bool:
	var cost := repair_cost()
	if not needs_repair() or money < cost:
		return false
	add_money(-cost)
	hp[equipped] = bike()["hp"]
	save_game()
	return true


func add_money(amount: int) -> void:
	money += amount
	money_changed.emit()


# ---- rider settings ------------------------------------------------------

func wkg() -> float:
	return ftp / maxf(weight_kg, 30.0)


func weight_text() -> String:
	return "%d lbs" % roundi(weight_kg * LB_PER_KG) if units == "lbs" else "%d kg" % roundi(weight_kg)


const RIVAL_SPREAD := 0.05   # the strongest / weakest rival is 5% above / below the base

## A rival's FTP in watts: the player's W/kg from the menu (FTP / weight), spread 5% either way per rival, times the
## rival's own weight `rider_mass`, so they climb like you would. They ride at rival_share() of it, by difficulty.
func rival_ftp(info: Dictionary, rider_mass: float) -> float:
	# the roster ftp (215-275) maps onto a personal spread of -5% .. +5% around the menu W/kg
	var spread := clampf((float(info["ftp"]) - 245.0) / 30.0, -1.0, 1.0) * RIVAL_SPREAD
	return wkg() * rider_mass * (1.0 + spread) * float(info.get("ftp_pct", 1.0))   # "ftp_pct" trims a rival further


## The share of their FTP rivals ride at, by difficulty: the same in town and in a race.
func rival_share() -> float:
	return float(DIFFICULTIES[difficulty]["share"])


func rival_mass(i: int) -> float:
	return 68.0 + (i % 3) * 3.0


## What every rival rides, in town and in races (Maillot Max and Thunder Thighs McGee too): a middle-of-the-road bike,
## the middle of the five bikes for sale on every count, whatever the difficulty. Only your bike changes with what you
## buy, so a better bike makes you faster and nobody else.
const RIVAL_BIKE := {"name": "Club Racer", "mass": 8.3, "cda": 0.32, "crr": 0.0056, "hp": 110.0, "gravel": 0.68, "turn": 1.05,
	"color": Color(0.55, 0.6, 0.7)}


func rival_bike() -> Dictionary:
	return RIVAL_BIKE


## True while riding a fixed-gear bike: no shifting, no brakes.
func fixed_gear() -> bool:
	return bike().get("fixed", false)


func set_rider(r: String) -> void:
	rider = r if RIDERS.has(r) else "boy"
	Sprites.player_sheet = RIDERS[rider]["sheet"]


func set_rival_count(n: int) -> void:
	rival_count = clampi(n, 1, MAX_RIVALS)
	Talk.set_count(rival_count)


# ---- physics -----------------------------------------------------------

## Steady-state speed (m/s) for a given power and grade (fraction, 0.05 = 5%). Rider mass defaults to the player's weight.
## How fast McGee goes on flat smooth boards (m/s): THUNDER_PACE of your FTP on RIVAL_BIKE, at THUNDER_MASS.
func thunder_speed() -> float:
	var b := rival_bike()
	return speed_from_power(ftp * THUNDER_PACE, b["mass"], b["cda"], VELO_CRR, 0.0, THUNDER_MASS)


## The watts it takes you to match McGee on your current bike (flat, smooth boards): beat this to beat him.
func thunder_watts() -> float:
	return power_for_speed(thunder_speed(), bike()["mass"], bike()["cda"], VELO_CRR, 0.0)


## The other way round from speed_from_power: the watts that hold `v` m/s.
func power_for_speed(v: float, bike_mass: float, cda: float, crr: float, grade: float, rider_mass: float = -1.0) -> float:
	if rider_mass < 0.0:
		rider_mass = weight_kg
	var m := rider_mass + bike_mass
	var theta := atan(grade)
	return v * (m * GRAVITY * (sin(theta) + crr * cos(theta)) + 0.5 * AIR_RHO * cda * v * v) / 0.975


func speed_from_power(power: float, bike_mass: float, cda: float, crr: float, grade: float, rider_mass: float = -1.0) -> float:
	if rider_mass < 0.0:
		rider_mass = weight_kg
	var m := rider_mass + bike_mass
	var theta := atan(grade)
	var roll := m * GRAVITY * (sin(theta) + crr * cos(theta))
	var p := maxf(power, 0.0) * 0.975
	var lo := 0.0
	var hi := 28.0
	for i in 18:
		var mid := (lo + hi) * 0.5
		var need := mid * (roll + 0.5 * AIR_RHO * cda * mid * mid)
		if need > p:
			hi = mid
		else:
			lo = mid
	return lo


# ---- save --------------------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Wipes the save and resets progress (money, garage, stats). Rider settings (FTP, weight, rivals) are kept.
func new_game() -> void:
	if not no_save:   # (a test run's New game leaves the player's save alone)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	money = START_MONEY
	owned = [0]
	hp = {0: bikes[0]["hp"]}
	equipped = 0
	deliveries = 0
	race_wins = 0
	rival_order = []
	for r in Talk.roster:
		rival_order.append(r["short"])
	rival_order.shuffle()   # a new game gets a random field
	Talk.set_count(rival_count)
	money_changed.emit()
	_dev_money()


var no_save := OS.has_environment("PIZZA_NO_SAVE")


func save_game() -> void:
	if no_save:   # dev helpers (tests, screenshot runs, the event viewer) never touch the player's save
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	var hp_out := {}
	for k in hp:
		hp_out[str(k)] = hp[k]
	f.store_string(JSON.stringify({"money": money, "owned": owned, "hp": hp_out, "equipped": equipped,
		"deliveries": deliveries, "race_wins": race_wins,
		"ftp": ftp, "weight_kg": weight_kg, "units": units, "difficulty": difficulty, "rival_count": rival_count, "rival_order": rival_order, "setup_done": setup_done, "rider": rider,
		"season": Season.choice}))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		# the game used to be called "Pizza City": bring the save over from its old user folder once
		var old := OS.get_user_data_dir().get_base_dir().path_join("Pizza City").path_join(SAVE_PATH.get_file())
		if not FileAccess.file_exists(old):
			return
		DirAccess.copy_absolute(old, ProjectSettings.globalize_path(SAVE_PATH))
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	money = int(d.get("money", money))
	owned = []
	for o in d.get("owned", [0]):
		owned.append(int(o))
	hp = {}
	var saved_hp: Dictionary = d.get("hp", {})
	for k in saved_hp:
		hp[int(k)] = float(saved_hp[k])
	equipped = int(d.get("equipped", 0))
	deliveries = int(d.get("deliveries", 0))
	race_wins = int(d.get("race_wins", 0))
	ftp = clampf(float(d.get("ftp", ftp)), 50.0, 600.0)
	weight_kg = clampf(float(d.get("weight_kg", weight_kg)), 30.0, 200.0)
	units = "lbs" if d.get("units", units) == "lbs" else "kg"
	difficulty = d.get("difficulty", difficulty) if DIFFICULTIES.has(d.get("difficulty", "")) else "medium"
	rival_count = clampi(int(d.get("rival_count", rival_count)), 1, MAX_RIVALS)
	rival_order = Array(d.get("rival_order", []))
	setup_done = bool(d.get("setup_done", false))
	set_rider(str(d.get("rider", "boy")))
	Season.set_choice(str(d.get("season", "auto")))
	if not owned.has(equipped):
		equipped = 0
	if not hp.has(equipped):
		hp[equipped] = bikes[equipped]["hp"]
