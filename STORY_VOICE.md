# Grove voice audition

The eight English story clips are AI-generated. Characters, words and timing come from the project's existing Grove captions. Channel labels stay on screen. Hints, prompts and routine feedback stay silent.

In **Controls and sound**, use the D-pad to reach **AI-generated story voice** below master volume. Left and right change this profile's level in 10% steps. The default is 80%. At zero, **Captions only** leaves all other sound in place. Start saves the setting. Changes to a muted line take effect on the next cue.

Compare both modes on the same passage. Listen for a shift in urgency, ask what each player understood, and check whether the pair can still talk over the mix. The clips last 3.46–6.10 seconds within the original 9- or 18-second windows. A new caption or hint can interrupt a reading immediately. Neither mode delays play. Human listening and emotion checks remain open.

## Permissions and production

- [Supertone Inc., Supertonic 3](https://huggingface.co/Supertone/supertonic-3/tree/3cadd1ee6394adea1bd021217a0e650ede09a323) © 2026. Verified the ONNX files, configuration, voice presets and licence against the publisher's file hashes for this revision.
- The [BigScience Open RAIL-M licence](https://huggingface.co/Supertone/supertonic-3/blob/3cadd1ee6394adea1bd021217a0e650ede09a323/LICENSE) permits content creation (§5). The licensor claims no rights in generated output subject to the licence (§6). This fictional game can distribute the rendered audio under those conditions. Keep the explicit AI disclosure with playback and any standalone samples, and observe Attachment A, including its restrictions on impersonation. Model redistribution terms (§4) apply separately.
- Local synthesis used the [Supertonic Python SDK](https://pypi.org/project/supertonic/1.3.1/) (MIT). No reference recordings, voice cloning, external samples, paid services or project uploads. Only finished 24 kHz mono Ogg Vorbis files and their Godot import settings ship. No model, SDK, hosted API or system voice is needed.
- Cue 01 blends M1/M4/M3 (61/25/14%) through a narrow radio filter. Cue 04 blends F4/M1/M4 (40/40/20%) with light modulation. The remaining cues blend F5/F1/F3 (48/31/21%) with a closer sound. Individual phrases have directed pauses, pacing, pitch and emphasis. Each file carries an AI disclosure in its Vorbis tags.

## Integration and check

Add one `preload("res://story_voice.gd").new()` child to the client view. Immediately after updating the subtitle each frame, call

```gdscript
story_voice.present(Session.Campaign.REGIONS[net.chapter], narration.text, controls.voice_volume.value)
```

The slider supplies linear gain from 0 to 1. Call `story_voice.present("", "", 0.0)` when leaving gameplay or returning to the menu, including on disconnect. Keep subtitle updates unconditional.

Run `"$GODOT" --headless --path game --script ../tests/story_voice.gd` with Godot 4.5.1.
