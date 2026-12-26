# Before Kan goes public

The first public release reads **printed text only**, in Sinhala, Tamil and English. Money comes later (see the end).

Every box must be ticked. If one fails, we fix it and test again; we do not lower the bar to ship.

## Safe

- [ ] No wrong number spoken with confidence in at least 100 real items (medicine, bills, packets), across all three languages
- [ ] Every reading that leaves lines out says so, on both Android and iPhone
- [ ] No network access in the release build (CI checks each Android build)

## Works on real phones

- [ ] [PHASE0.md](PHASE0.md) passed on at least 3 used phone models, one of them Android 9 or older
- [ ] 50 reads in a row on each phone without a crash or a freeze
- [ ] Usable with TalkBack and VoiceOver turned on

## Works for people

- [ ] At least 5 blind or low-vision testers finished [TESTERS.md](TESTERS.md), at least 3 of them in Sri Lanka
- [ ] At least 4 of the 5 got through the first start without help
- [ ] Sinhala phrases checked by a native speaker, signed in [TRANSLATIONS.md](TRANSLATIONS.md)
- [ ] Tamil phrases checked by a native speaker, signed in [TRANSLATIONS.md](TRANSLATIONS.md)

## Ready for the stores

- [ ] kan@afflu.ca receives mail
- [ ] Google Play upload key made and saved ([PLAY_STORE.md](PLAY_STORE.md))
- [ ] Google Play closed test: 12 testers opted in for 14 days in a row
- [ ] Store text checked in all three languages, with no mention of reading money

## Money: not in this release

A misread note costs someone real money. Money reading gets its own release, after it reads every current note correctly at least 99% of the time and says "not sure" for the rest.
