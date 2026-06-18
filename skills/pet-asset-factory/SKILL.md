---
name: pet-asset-factory
description: Generate Open Coding Desktop Pet asset recipes, image prompts, video prompts, and local import instructions for green-screen loop animations.
---

# Pet Asset Factory

Use this skill when creating or preparing animated pet assets for Open Coding Desktop Pet.

Workflow:

1. Read the target pet character brief.
2. Create `asset-recipe.json` using `templates/asset-recipe.schema.json`.
3. Generate a first-frame prompt and an end-frame prompt. For looped states, use the same canonical pose for both.
4. Generate a video prompt that requires pure green background `#00FF00`, no shadows, no reflections, no text, no logos, and a return to the starting pose.
5. Provide `petctl import-video` instructions for local chroma key and package writing.

Do not assume a specific video provider. If the user names Luma, Kling, Runway, Bedrock, or ComfyUI, format provider-specific notes separately from the provider-neutral recipe.
