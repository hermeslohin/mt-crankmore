extends Node
## The rival pizza bikers and their (family-friendly) trash talk. `roster` holds all eight; `rivals` is the
## first Game.rival_count of them, the ones actually riding (set_count changes it).
## Placeholders: {n} = the player, {o} = another rival, {r} = the speaker.
## "attack" (0-1): how often they break away from the group in a race (see race.gd ATTACK_EVERY).

var roster: Array = [
	{"name": "Cryptic Carl", "short": "Carl", "attack": 0.5, "color": Color(0.6, 0.35, 0.9), "ftp": 238.0, "speed": 3.9,
		"sig": ["Mothman delivers faster than you. Just saying.", "They don't want you to know this, but I'm winning.", "That was no pothole. That was a cover-up.", "The moon landing was faked. Your sprint was too.", "Pigeons are government drones. Don't trust the one following you.", "I'm not saying you're slow. I'm saying THEY made you slow.", "Bigfoot owes me twenty bucks and a pizza.", "My helmet's lined with tinfoil. Aerodynamic tinfoil."]},
	{"name": "Super Sarah", "short": "Sarah", "attack": 0.6, "color": Color(0.9, 0.2, 0.25), "ftp": 222.0, "speed": 3.6,
		"sig": ["Have no fear, Super Sarah is here!", "My cape makes me 12% faster. Scientifically.", "I can't be late. I have to save the city. And deliver pizza.", "Is it a bird? Is it a plane? No, it's me, lapping you.", "My only weakness is garlic knots. And you're not one.", "Stand back, citizen! Heroics in progress!", "Every pizza I deliver is a rescue mission.", "My sidekick is a garlic knot named Gary."]},
	{"name": "Cadence Carla", "short": "Carla", "attack": 0.2, "color": Color(0.1, 0.75, 0.75), "ftp": 262.0, "ftp_pct": 0.9, "speed": 4.1,
		"sig": ["My cadence is 92. Yours is... a rumor.", "Statistically, you're losing.", "I've calculated your odds. Rounding error.", "My power meter just filed a complaint about you.", "Your watts per kilo are a fraction. A sad one.", "I ran the numbers. They ran away from you.", "I've got a spreadsheet of your mistakes. It has tabs.", "Optimal line. Optimal gear. Optimal smugness."]},
	{"name": "Wheelie Wanda", "short": "Wanda", "attack": 0.85, "color": Color(1.0, 0.4, 0.7), "ftp": 246.0, "speed": 4.0,
		"sig": ["Watch this wheelie! ...Did you watch? Rewind!", "I'm not showing off. This is just how I ride.", "Smile, I'm in your rearview mirror's highlight reel!", "Front wheels are optional. Ask my bike.", "I did that whole corner on one wheel. You did it on hope.", "Like and subscribe! Oh, you're still here?", "My bike has more followers than you.", "Wheelie to the left, wheelie to the right, YOU to the back."]},
	{"name": "Gear Grinder Gus", "short": "Gus", "attack": 0.3, "color": Color(0.5, 0.4, 0.3), "ftp": 275.0, "speed": 4.2,
		"sig": ["Back in my day we delivered uphill both ways.", "Kids these days and their fancy 'derailleurs'.", "I've worn out more chains than you've had hot dinners.", "I've got socks older than you, and they're faster.", "In my day pizzas were square and so were the wheels.", "Eh? Speak up, I can't hear you over me winning.", "This bike's older than the mountain. So am I.", "Gears are a fad. Like the internet."]},
	{"name": "Margherita Maya", "short": "Maya", "attack": 0.45, "color": Color(0.35, 0.8, 0.35), "ftp": 252.0, "speed": 4.0,
		"sig": ["Aw, sweetie, bless your little pedals.", "I'd say good luck, but I'd be lying. Nicely.", "Don't worry, there's always second place! (It's mine, though.)", "Oh honey, you tried! That's what counts. It doesn't, but still.", "Love the effort! Hate the result. For you, I mean.", "I baked you a cookie for when you lose. Chocolate chip!", "You're doing amazing, sweetie! Amazingly slow.", "I'll pray for your legs. Out loud. In church."]},
	{"name": "Tubeless Tony", "short": "Tony", "attack": 0.1, "color": Color(0.95, 0.85, 0.2), "ftp": 215.0, "speed": 3.5,
		"sig": ["Dude. Chill. I'm winning, but, like, chill.", "Nap time after this one, bro.", "Is it already over? I was vibing.", "Bro, I won that last race asleep. Like, actually.", "The secret is flip-flops on the pedals, man.", "Winning is just, like, a state of mind. And legs.", "My tyres don't have tubes. My brain doesn't either.", "Woah. Did the mountain just get bigger? Or am I small?"]},
	{"name": "Karate Kim", "short": "Kim", "attack": 0.75, "color": Color(0.85, 0.85, 0.9), "ftp": 258.0, "speed": 4.1,
		"sig": ["I'm a black belt. In pedaling, too.", "Hi-YAH! That was me passing you.", "Focus. Breathe. Win.", "The wise rider does not look back. I looked. You're far.", "My sensei rode a unicycle. Uphill. In the snow.", "Wax on, pedal off. That's how I passed you.", "I've snapped boards. I'll snap your lead.", "My pedals are nunchucks. Don't ask."]},
]

var _lines := {
	"race_start": [
		"Mt. Crankmore doesn't care about your feelings, {n}.",
		"I hope you stretched. Your legs will need it.",
		"Last one to the summit buys the garlic knots!",
		"Hey {n}, nice bike. Did it come with a spare tire... for your ego?",
		"Smell that? That's victory. And pepperoni.",
		"Ready to eat my dust, {n}? It's gluten-free.",
		"Bet you a large pepperoni I beat you, {n}. Bring cash.",
		"My warm-up is your whole race, {n}.",
		"Nice helmet, {n}. Protects that ego nicely.",
		"Clip in, {n}. Or don't. It's funnier if you don't.",
		"Remember, {n}: it's not a race until somebody cries into their helmet.",
		"Fun fact: I've never lost a race I won.",
		"On your marks, get set, get ready to watch my wheels, {n}!",
		"I had a big breakfast. Three slices. You're in trouble.",
		"If you hear panting, that's me. If you hear sobbing, that's you.",
	],
	"race_pass_player": [
		"Beep beep, coming through, {n}!",
		"See you at the top, slowpoke!",
		"Bye-bye, {n}! Don't forget to breathe!",
		"Passing on the left! Crying on the right!",
		"That hill must feel steep from back there.",
		"Wave bye-bye, {n}! Bigger! I can't see you from up here!",
		"Enjoy my slipstream, {n}. Smells like oregano.",
		"I'd stay and chat, {n}, but I'm WINNING.",
		"You dropped something, {n}. Your dignity. Back there.",
		"Mind the gap, {n}! Oh wait, that's the gap I just made.",
		"Tell the summit I said hi, {n}!",
		"Don't take it personally, {n}. Take it physically.",
		"Look at that, I'm in front! Mom, are you watching?",
		"{n}, your wheel is lovely. I'll be using it.",
	],
	"race_player_pass": [
		"Hey! No fair! I was saving my legs!",
		"Okay {n}, you can pass me. For now.",
		"Enjoy the view from the front. It won't last.",
		"Lucky move, {n}. I let you.",
		"My tire was flat. Both of them. Imaginary flats count.",
		"I let you pass because I'm generous. And tired. Mostly generous.",
		"Did you just pass me? Who said you could pass me?!",
		"Okay that hurt my feelings, {n}. Pedal slower.",
		"Rude. Rude and fast. The worst combination.",
		"Alright {n}, who gave you the good legs?",
		"Ooh, sneaky! I was admiring the scenery.",
		"I'll be right behind you, {n}. Very, very right behind you.",
		"That's fine. I wanted to see how it feels to be in the draft.",
		"Go on, {n}. Tow me to the line.",
	],
	"race_leading": [
		"The front looks scary, {n}. Don't get dizzy up there.",
		"{n} is leading?! Somebody check the weather.",
		"Don't get used to it, {n}.",
		"Leading suits you, {n}. Like a borrowed jersey. Two sizes too big.",
		"Hey {n}, the wind's blowing on you now. How's that feel?",
		"Enjoy the front, {n}. We're just letting you tire yourself out.",
		"Are you lost, {n}? The front is that way. Oh, it's you.",
		"Nice view from up there, {n}? It's about to change.",
		"{n} out in front. Somebody write that down.",
		"Nobody tell {n} that the hill gets steeper.",
	],
	"race_attack": [
		"See ya, suckers! I'm off the front!",
		"Catch me if you can, {n}!",
		"Who's coming with me? Nobody? Fine!",
		"Sitting in is for sandwiches. ATTACK!",
		"Enjoy the draft, bunch. I'm out!",
		"Too slow, {o}! I'm going solo!",
		"This group smells like garlic knots. Later!",
		"Bye-bye, peloton! Tell my mom I was brave!",
		"Allez! Allez! Allez, me!",
		"Was that a gap? I think that was a gap!",
		"Nothing personal, bunch. Just pure speed!",
		"Don't chase me. You'll only hurt yourselves!",
		"Plan A: go fast. Plan B: go faster!",
		"I'm not running away. I'm running TOWARDS the finish.",
	],
	"race_bear": [
		"BEAR!! Every rider for themselves!",
		"I don't have to outrun the bear, {n}. I just have to outrun YOU.",
		"Nobody make eye contact with the bear!",
		"Is that bear drafting you, {n}? Bold strategy.",
		"Throw it a pepperoni and keep pedaling!",
		"The bear's wearing a race number! Since when?!",
		"Play dead, {n}! You've been practising all race!",
		"That bear has a better FTP than all of us.",
		"That bear looks hungry, and I'm mostly carbs!",
		"Bear! Bear! Bear! Why is it always the bear?",
		"Nobody told me this race came with a mascot!",
		"Good bear. Nice bear. Please don't eat my bike.",
		"I'm not scared. This is just my fast face.",
	],
	"race_wildlife": [
		"Oh deer. Oh deer oh deer oh deer.",
		"Watch the wildlife, {n}! They have right of way!",
		"That deer has better form than you, {n}.",
		"Even the deer are passing you, {n}.",
		"A goat just gave me the stink eye.",
		"Moose on the loose! MOOSE ON THE LOOSE!",
		"That squirrel's out-sprinting you, {n}.",
		"Is that a moose? Moose have the right of way, {n}.",
		"Hello, Mr. Squirrel! Please don't judge my pedaling.",
		"The wildlife is cheering. Mostly for me.",
		"Careful, {n}! That marmot has a bone to pick with you.",
	],
	"race_air": [
		"Show-off! ...Okay, that was sick.",
		"Nice air, {n}! Shame about the landing. Kidding. Mostly.",
		"Did {n} just fly? Somebody check their bike for wings.",
		"Ten points for style, zero for humility.",
		"{n} got so much air the birds filed a complaint.",
		"Wings! Who gave {n} wings?!",
		"Land it! Land it! ...Okay, close enough.",
		"Do it again, {n}! I wasn't looking!",
		"Is it a bird? Is it a plane? Oh, it's just {n}.",
		"That was big air. Medium landing.",
		"I'd do that, but my bike is afraid of heights.",
	],
	"race_log": [
		"Bunny hop! Look at you, {n}!",
		"Who leaves a whole tree on a race course?!",
		"Logs: one. Your rear rim: zero.",
		"Timber! Oh, it's already down.",
		"Nice hop, {n}. The log is unimpressed.",
		"Who's chopping trees during a race?!",
		"Respect the log, {n}. The log was here first.",
		"Hop, hop, hooray! ...Please don't hit it.",
		"Somebody call a lumberjack!",
	],
	"race_splash": [
		"Wet socks for the rest of the race, {n}! Enjoy!",
		"Hope your pizza box is waterproof!",
		"Splash zone! Splash zone!",
		"That creek is colder than your chances, {n}.",
		"Free car wash! You're welcome, {n}!",
		"Swimming isn't in the rules, {n}!",
		"Now your shoes go squelch. Squelch squelch.",
		"Is the water wet? Asking for {n}.",
		"Hey, free sock wash!",
		"Cannonball! Oh wait, that was your bike.",
		"Don't forget to wring out your jersey, {n}!",
	],
	"race_win_rival": [
		"Another victory, extra cheese. You're welcome.",
		"Winner winner pizza dinner!",
		"Too easy. Somebody get me a towel and a slice.",
		"Better luck next time, {n}. Maybe train on a smaller hill.",
		"I'll sign your pizza box if you ask nicely, {n}.",
		"First place tastes like extra cheese. You wouldn't know.",
		"Podium photo! Can someone hold {n} back out of the shot?",
		"Sorry, {n}, did I pass you? I didn't see you back there.",
		"First place smells like oregano.",
		"Where's my trophy? Is it shaped like a pizza?",
		"Another one for the wall. The wall is now full.",
	],
	"race_win_player": [
		"WHAT? {n} won?! The mountain is broken!",
		"Fine. FINE. Nice ride, {n}. I hate that I mean it.",
		"This never happened. Nobody tell my mom.",
		"Alright {n}, you've earned my respect and zero of my pizza.",
		"I demand a recount! Of... the laps! Something!",
		"Did you eat a turbo for breakfast, {n}?!",
		"This is fine. I'm fine. I'm totally fine. Rematch.",
		"{n}, I let you win. Obviously.",
		"Nice one, {n}. I'll get you next time. I swear on my pizza cutter.",
		"I demand a recount. Of the pepperoni.",
		"Wow. Okay. I'm not mad. I'm just really, really breathing.",
	],
	"race_lose_player": [
		"Better luck next time, {n}. Try pedaling!",
		"I'd offer you a ride down, but I'm busy winning.",
		"You looked great out there. Mostly from behind.",
		"Participation trophies are in the lobby, {n}!",
		"Don't cry, {n}. Tears make the saddle slippery.",
		"Same time next week? I love winning on a schedule.",
		"Good effort, {n}! Said nobody watching.",
		"Don't worry, {n}, the mountain isn't going anywhere. Neither were you.",
		"Chin up, {n}! It's the only thing I could see from in front.",
		"Maybe next time bring a bigger engine. Or an engine.",
		"You were so close! If 'close' means 'far away', then yes.",
	],
	"order_stolen": [
		"Thanks for the pizza, {n}! Too slow!",
		"Mmm, that order was delicious. Well, will be.",
		"Snooze you lose, {n}!",
		"Finders keepers, pedal-pushers!",
		"The early bird gets the pepperoni.",
		"Did you take a scenic route, {n}? Because I took your order.",
		"Your pizza, my tip. Thanks, {n}!",
		"I'll tell the customer you said hi, {n}.",
		"Order snatched! I'm basically a pizza ninja.",
		"Special delivery from yours truly. Sorry, {n}!",
		"This one's got my name on it. In sauce.",
		"The pizza is mine, the glory is mine, the tip is mine!",
		"Better hurry next time, {n}. Pizza waits for no one!",
	],
	"order_won": [
		"Hey! That was MY pizza, {n}!",
		"Beginner's luck, {n}. Beginner's luck.",
		"Fine, keep it. I wasn't hungry anyway.",
		"Whoa, {n} can pedal! Who knew?",
		"Enjoy it. The next one is mine.",
		"I was going to deliver that. Eventually. After lunch.",
		"Fine! I'll take the next one. And the one after.",
		"Lucky, {n}. The road was downhill for you, I bet.",
		"You're quick, {n}. I'm taking notes.",
		"Hmph. I'll get the next one. Probably.",
		"Okay, that was fast. But was it hot?",
		"I let you have that one. For morale.",
	],
	"delivered": [
		"Delivery complete, {n}? Cute. I did three already.",
		"A tip? You shouldn't have. (Please keep the change.)",
		"Not bad, {n}. Not great, but not bad.",
		"Look at {n}, doing real-person things.",
		"Oh look, {n} found the right address. First time?",
		"Did the customer tip you in pity, {n}?",
		"One pizza? I do one before breakfast.",
		"One down, {n}! Only forty-seven to go to catch me.",
		"Hot and on time? Who ARE you?",
		"{n}, you've got the sauce stains of a professional.",
		"A delivery well delivered. I'd tip you. If I had pockets.",
	],
	"late": [
		"Cold pizza, {n}? That's a breakfast, not a delivery.",
		"No pay for popsicle pepperoni, {n}!",
		"I could hear that pizza shivering from here.",
		"Pro tip, {n}: pedals go round faster than that.",
		"That pizza's colder than a penguin's toes, {n}.",
		"Was it delivered or fossilised, {n}?",
		"Customer called. They want a refund AND a hug.",
		"That pizza is a frisbee now, {n}.",
		"Did you stop for a nap, {n}? It's a delivery, not a stroll.",
		"The customer called. They're wearing mittens to eat it.",
		"Cold cheese is a crime, {n}!",
	],
	"rival_delivered": [
		"Another happy customer! Another full wallet!",
		"Delivered hot, delivered fast, delivered by me.",
		"Five stars! They wrote a poem about me. It rhymed.",
		"Cha-ching! Who needs a car when you've got calves?",
		"Hot pizza, hot wheels, hot me.",
		"Another one! I should get a pizza on my gravestone.",
		"They tipped me in garlic knots. Best currency.",
		"Hot pizza, happy people, and a perfect parking job.",
		"Another order delivered. I'm basically a hero.",
		"My legs are tired, but my wallet is delighted!",
		"They asked for my autograph. I signed the box.",
	],
	"crash_player": [
		"Ooooh, that's gonna leave a mark!",
		"Walls are not part of the route, {n}.",
		"Brakes are the lever on the left, {n}!",
		"Nice crash. I'd give it a 7.5.",
		"{n} found the building the hard way!",
		"Gravity: undefeated. Again.",
		"Was that a crash or interpretive dance, {n}?",
		"I'd help you up, {n}, but I'm on a tight schedule.",
		"Ouch! The ground says hi, {n}!",
		"Do you need a map, {n}? Or a helmet? Or a wall?",
		"That looked like it hurt. A lot. Can you do it again?",
		"Are you okay, {n}? Say something. Anything. Not 'ouch'.",
		"I give it an 8 for effort. A 3 for landing.",
	],
	"er": [
		"Say hi to the nurses, {n}!",
		"Hope you have good insurance, {n}!",
		"Cars: 1, {n}: 0.",
		"Look both ways, {n}! It's not just a suggestion!",
		"I'll deliver your pizzas while you heal. All of them.",
		"Bandages come in cheese-shaped now, I hear.",
		"The hospital has a {n} loyalty card now.",
		"They're naming a ward after you, {n}.",
		"Bring me back a lollipop, {n}!",
		"Remember, {n}: eat your vegetables and look both ways.",
		"The nurses have your name on speed dial, {n}.",
		"I'd send flowers, but I only have pepperoni.",
		"Get well soon, {n}. The leaderboard is waiting.",
		"That car had it coming. Probably.",
	],
	"bike_destroyed": [
		"Rest in pieces, trusty bike.",
		"That bike had a good run. A short run, but good.",
		"Hold a moment of silence... okay, moment's over, I'm going!",
		"That's not a bike any more, {n}. That's modern art.",
		"Quick, call the bike's next of kin!",
		"I'll miss that bike. Not you. The bike.",
		"He was a good bike. He had so many spokes.",
		"Another bike gone to the great garage in the sky.",
		"Take a moment. Then buy a new one. Preferably from the shop with the loud sign.",
	],
	"new_bike": [
		"Ooh, shiny! Did it come with legs?",
		"A new bike won't fix your cadence, {n}.",
		"Fancy wheels! Still need to pedal them, though.",
		"Nice upgrade, {n}. I'm only a little bit scared.",
		"New bike smell! Shame about the rider.",
		"Did you rob a bank, {n}? Asking for me.",
		"Shiny! Now crash it like the last one.",
		"Is that new bike a gift or a cry for attention?",
		"Nice bike, {n}. Does the engine come with it?",
		"New bike, same legs. We'll see about that.",
		"Shiny! Can I touch it? ...Okay, I touched it.",
		"Now you've got the bike, {n}. All you need is the legs.",
	],
	"trash_bike": [
		"Is that a bike or a cry for help, {n}?",
		"I've seen better bikes in a recycling bin.",
		"{n}, your bike called. It wants to retire.",
		"The squeaking makes a nice rhythm. Slow, though.",
		"Save up, {n}! The bike shop has actual bikes!",
		"Your chain's held on with hope and chewing gum, {n}.",
		"That bike rattles louder than my grandpa's teeth.",
		"Is that rust or a racing stripe, {n}?",
		"Is that bike held together by hope, {n}?",
		"The squeak is the only thing keeping you cool.",
		"{n}, even the dumpster misses that bike.",
		"Is it a bike? Or a museum exhibit?",
		"I've seen shopping carts with better gearing.",
	],
	"rival_crash": [
		"My bike! My beautiful bike! ...Oh, it's fine.",
		"Nobody saw that. NOBODY.",
		"That curb came out of nowhere!",
		"Ow. The ground is very hard today.",
		"The road moved! I saw it move!",
		"I meant to do that. It's a new trick.",
		"Nobody laugh. I can hear you laughing.",
		"I meant to do that. Totally. On purpose.",
		"The ground came out of nowhere!",
		"I'm fine! The bike is fine! Everything is fine!",
		"Don't look at me. I'm having a moment.",
		"Who put that curb there?!",
	],
	"pu_hit_player": [
		"Special delivery, {n}! Extra cheese, extra splat.",
		"Bullseye! Pizza frisbee hall of fame, baby.",
		"Oops, did that hurt? Asking for a pepperoni.",
		"That's what we call a hot drop, {n}.",
		"Stay down there, {n}. The view's nice.",
		"Pizza to the face! Delivery complete!",
		"Hot sauce, hot shot, hot mess. That's you, {n}.",
		"Gotcha! Free sample, {n}!",
		"Pizza frisbee, hot off the press!",
		"Sorry, {n}. Well, not sorry.",
		"That was a perfect throw, if I do say so myself!",
		"Splat! Right on target!",
	],
	"pu_ouch": [
		"Hey! Who throws a pizza?!",
		"I've got sauce in my ears, {n}!",
		"Not cool, {n}. Not cool at all.",
		"My jersey! This was dry clean only!",
		"I'll remember this, {n}. I have a great memory for toppings.",
		"Is that pepperoni in my helmet?!",
		"{n}, I'm sending you the cleaning bill!",
		"Who taught {n} to throw like that?!",
		"My hair! Do you know how long this takes?",
		"That frisbee has no manners, {n}.",
		"Rude! Who's teaching you to throw?",
		"Sauce in my eyes! My lovely eyes!",
	],
	"banter": [
		"{o}, your cadence is a crime scene.",
		"Hey {o}, I'll race you for the last slice!",
		"{o} still uses a bell. A BELL.",
		"{o}, your bike's so heavy it has its own gravity.",
		"Rumor has it {o} brakes for pigeons.",
		"{o}, you ride like you're delivering soup.",
		"I saw {o} stuck behind a golf cart. Embarrassing.",
		"{o}'s pizza always arrives... eventually.",
		"Is {o} even pedaling or just vibing?",
		"{o}'s bike is held together with string cheese.",
		"{o} got lapped by a parade float once. True story.",
		"{o}, the mountain called. It's laughing at you.",
		"Rumour has it {o} trains on a stationary bike. It's still winning.",
		"{o} named their bike. It's called 'Sorry'.",
		"{o}, you pedal like a shopping trolley with one bad wheel.",
		"{o} once got lost in a roundabout. For an hour.",
		"Hey {o}, your helmet's on backwards. Oh, that's your face.",
		"{o}'s bike has more squeaks than a mouse choir.",
		"Did {o} get lost again? Somebody fetch a map.",
		"{o} brakes for everything. Even leaves.",
		"I bet {o} can't ride without hands. Or with them.",
		"If {o} were any slower, they'd be going backwards.",
		"{o}, I've seen snails with more aggression.",
		"I'd say {o} rides like a champion, but champions ride fast.",
		"{o} wears a helmet to bed. Allegedly.",
	],
	"idle": [
		"Anyone want to trade a bike for a really good pizza joke?",
		"Another day, another dozen deliveries!",
		"I could ride this town blindfolded. (I won't. Safety first.)",
		"Whistler's got nothing on Crankmore!",
		"Pro tip: pedal faster. You're welcome.",
		"Is that a bear? ...Oh, just a very hairy cyclist.",
		"If anyone finds my water bottle, it's the one shaped like a trophy.",
		"Crankmore traffic: two cars, one bear, and me.",
		"Stretch, ride, win, nap. The perfect day.",
		"I tip my helmet to nobody.",
		"Hear that? That's the sound of me being awesome.",
		"Pizza tastes better after a good ride.",
		"I rode past a goat today. It was faster than {n}.",
		"A smooth road, a hot pizza and a clear head. Perfect.",
		"Gear check: legs, lungs, lunch. Ready!",
		"Does anyone know where the best crust in town is?",
	],
	"idle_spring": [
		"Achoo! Who planted all these tulips?",
		"Spring cleaning: I'm sweeping you off the podium, {n}.",
		"Watch out for the ducklings! ...And for me, passing you.",
		"Fresh legs, fresh blossoms, fresh pizza. Spring rules.",
		"The bees are drafting me. Smart bees.",
		"Puddles everywhere! Splash zone, {n}!",
		"The blossoms are out, and so are my elbows.",
		"Rain, sun, rain, sun. Make up your mind, spring!",
		"Puddles are just free car washes for bikes.",
		"Spring: when the roads wake up and so do the potholes.",
	],
	"idle_summer": [
		"Summer in Crankmore: kites up, pizzas out!",
		"Somebody tell those kids I don't do frisbee. I do victory.",
		"Too hot for a jacket, perfect for a jersey.",
		"Beach volleyball later? You can be the net, {n}.",
		"Sunburn on my arms, victory in my heart.",
		"Ice cream's melting faster than {n}'s lead.",
		"Hot enough to melt cheese in the saddlebag!",
		"Sunscreen on, helmet on, ego on.",
		"Ice cream break after the next delivery? I'm buying. Maybe.",
		"My jersey is 80% sweat and 20% pride.",
	],
	"idle_fall": [
		"Pumpkin spice pizza. Don't knock it till you've tried it.",
		"Leaves are falling, and so are your standings, {n}.",
		"Careful, wet leaves on the corners! (I hope you slide.)",
		"Sweater weather! Still beat you in shorts.",
		"Crunch crunch! Leaves, or {n}'s knees?",
		"Fall means harvest. I'm harvesting wins.",
		"Crunchy leaves are the best sound effects.",
		"It's cardigan season for everyone but me.",
		"Pumpkin season: when every delivery is a little bit orange.",
		"Fall: the season of falling leaves, and falling behind, {n}.",
	],
	"idle_winter": [
		"Snow tires? Never heard of 'em.",
		"Did that snowman just pass you, {n}?",
		"Skiers on the slopes, pizza on my bike, and you behind me. Perfect winter.",
		"Hot cocoa and a hot pizza. What a day.",
		"My fingers are frozen but my legs are on fire!",
		"My eyebrows are frozen. They're still smug.",
		"Snowball fight later? I've got a great arm, {n}.",
		"The snow is just a big, cold sponge for sound.",
		"Is that a snowflake on my pizza? Extra topping!",
		"Winter riding builds character. And icicles.",
		"Frozen toes, warm heart, hot pizza.",
	],
}

## How a rival looks saying each kind of line (their face in the message box; see Game.racer_says). Anything not
## listed is said with a smug look.
const MOODS := {"banter": "smug", "trash_bike": "smug", "order_stolen": "smug", "race_pass_player": "smug", "race_win_rival": "smug",
	"rival_delivered": "smug", "pu_hit_player": "smug", "crash_player": "smug", "late": "smug", "er": "smug", "bike_destroyed": "smug",
	"race_leading": "smug", "race_attack": "smug",
	"race_player_pass": "annoyed", "race_win_player": "annoyed", "race_lose_player": "annoyed", "order_won": "annoyed", "delivered": "annoyed",
	"race_bear": "shocked", "race_wildlife": "shocked", "race_log": "shocked", "pu_ouch": "shocked", "rival_crash": "shocked", "new_bike": "shocked",
	"idle": "happy", "idle_spring": "happy", "idle_summer": "happy", "idle_fall": "happy", "idle_winter": "happy", "race_start": "happy",
	"race_air": "happy", "race_splash": "happy"}

var rivals: Array = []
var _cooldown := 0.0
var _banter_clock := 14.0


func _ready() -> void:
	set_count(Game.rival_count)


func set_count(n: int) -> void:
	# the first n of this game's lineup (a New game shuffles it); a save without one keeps the roster order
	var pool: Array = []
	for nm in Game.rival_order:
		for r in roster:
			if r["short"] == nm:
				pool.append(r)
	for r in roster:
		if not pool.has(r):
			pool.append(r)
	rivals = pool.slice(0, clampi(n, 1, pool.size()))


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)


func line(cat: String, rival: int, other: int = -1) -> String:
	var pool: Array = _lines.get(cat, [])
	var sig: Array = rivals[rival]["sig"]
	var text := ""
	if (cat in ["race_start", "race_win_rival", "race_pass_player", "race_attack", "idle", "order_stolen"]) and randf() < 0.4:
		text = sig.pick_random()
	elif pool.is_empty():
		text = sig.pick_random()
	else:
		# with a single rival there's nobody else to name, so skip lines about "{o}"
		var usable := pool if rivals.size() > 1 else pool.filter(func(l: String): return not l.contains("{o}"))
		text = usable.pick_random() if not usable.is_empty() else sig.pick_random()
	if other < 0:
		other = (rival + 1 + randi() % (rivals.size() - 1)) % rivals.size() if rivals.size() > 1 else rival
	return text.replace("{n}", Game.player_name).replace("{o}", rivals[other]["short"]).replace("{r}", rivals[rival]["short"])


## Rival speaks if the global cooldown allows (or `force`).
func say(rival: int, cat: String, force: bool = false) -> bool:
	if _cooldown > 0.0 and not force:
		return false
	_cooldown = 2.5
	var text := line(cat, rival)
	Game.rival_say.emit(rival, text)
	var who: Dictionary = rivals[rival]
	Game.racer_says.emit(String(who["short"]).to_lower(), who["name"], text, MOODS.get(cat, "smug"), who["color"])
	return true


func say_random(cat: String, force: bool = false) -> bool:
	return say(randi() % rivals.size(), cat, force)


## Call every frame during free roam; occasionally the rivals needle each other and the player.
func tick_banter(delta: float) -> void:
	_banter_clock -= delta
	if _banter_clock > 0.0:
		return
	_banter_clock = randf_range(11.0, 20.0)
	var r := randi() % rivals.size()
	var cat := "banter"
	if randf() < 0.3:
		cat = "idle" if randf() < 0.5 else "idle_" + Season.current
	elif randf() < 0.3 and Game.equipped == 0:
		cat = "trash_bike"
	say(r, cat)
