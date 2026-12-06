# Motion prototype: time-to-contact warnings

An experiment, not a feature. It tests whether a phone camera can warn about something coming towards the user early enough to help, without crying wolf.

How it works: detect objects, track them, and measure how fast each one grows in the picture. Time to contact = size divided by growth rate. No distances or speeds are needed, and it works whether the user, the object or both are moving. Objects in the central walking path that will arrive within 3 seconds trigger beeps that speed up; under 1.5 seconds the banner says Stop.

Add clips to `clips/` (phone held at chest height, facing forward, walking normally). Push, and the "Motion prototype" workflow publishes annotated videos with the beeps to a release called motion-N.

Clips that help most: someone walking towards you, passing beside you, a bike or tuk-tuk approaching, walking towards a pole or wall, and a normal walk where nothing should trigger.

The detector cannot see poles, walls, steps or holes yet. Those need a different method (depth or ground segmentation) and come later. This would only ever add to the white cane, never replace it.
