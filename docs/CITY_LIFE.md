# Landly City life: cars, taxis, talking people, Club Verde

Everything here works for every hero (EP, Ziking, Goodshina, Star, Ella) in Landly City.
One button does it all: **ACTION** on mobile / **E** on keyboard. Its label changes with
what is next to the hero: RENT CAR, ENTER CAR, EXIT CAR, RETURN CAR, HIRE TAXI, STOP,
TALK, ENTER CLUB, LEAVE CLUB, BUY DRINK, SIT, STAND UP. A glowing marker shows where to stand.

## Cars
- 4 rental cars (with an owner standing next to each) and 2 taxis are parked around the city.
- **Rental:** talk to the owner (RENT CAR) → price per minute → RENT IT. Get in with ENTER CAR,
  drive with the joystick / WASD. The meter only runs while the hero is inside and shows
  time + coins paid on screen. EXIT CAR stops the meter. RETURN CAR ends the rental.
- **Taxi:** HIRE TAXI → choose HQ, Mission, Training, College, Defence, Villas or Spawn.
  The taxi drives along the city roads with the hero in the back; the meter charges per second.
  STOP & GET OUT ends the ride at any time. Running out of coins ends the ride / rental.
- Heroes sit in the seat with hands on the wheel (driving pose); the camera pulls back.

## People
- Walk up to anyone and press TALK. They stop, turn to the hero, talk (with subtitles and a
  text-to-speech voice where the device has one) and offer replies.
- Every so often a passer-by walks up to the hero by themselves with a question
  (directions, a selfie, small change...), and the hero answers from the reply buttons.

## Club Verde
- Green neon arch on the avenue. ENTER CLUB takes the hero inside: DJ booth, glowing dance
  floor, moving lights and lasers, dancers, a bar, stools and sofas, generated club music.
- BUY DRINK at the bar: Verde Fizz, Volt Cola, Mango Mocktail, Water (all alcohol-free, coins).
  The hero lifts the glass and drinks it.
- SIT on any free stool or sofa; STAND UP to leave the seat. LEAVE CLUB at the exit.

## Coins
Prices use the shared coin wallet (`BQGameState`). Coins are still test-mode grants — real
payments and ads are not configured yet.

## Files
- `scripts/city_interact.gd` – the interaction controller (child `CityInteract` of the player).
- `scripts/city_car.gd` – rentals/taxis: driving, road routes, collisions, lights, meter hooks.
- `scripts/club_verde.gd` – the club building, lights, dancers, bar, seats and music.
- `scripts/bq_pose_modifier.gd` – sit / drive / drink poses on any hero skeleton.
- `scripts/bq_voices.gd` – voices + subtitles helper.
- `tests/city_interact_test.gd` – 44 checks covering all of the above.

## Not done yet
- Voices use the device's text-to-speech; recorded voice acting is not included.
- No real payment provider; coin packs are test grants.
- Checked with Godot 4.6.3 (project targets 4.7.2) in headless + software-rendered screenshots.
