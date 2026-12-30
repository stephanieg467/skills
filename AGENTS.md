# Intro
These are my unique skills.
Most of them, I've taken great inspiration from other people's skills. Whenever adding a new skill, add a section in the README, for example: 
```
## Acknowledgments
* Inspired by the structure and logic of the `[original-skill-name](https://github.com)` by [Author/Org].
```

# Publishing
After verifying changes, commit and push only the files you changed unless I ask otherwise.

Once a skill change is on `main` on GitHub, run `scripts/update-installed-skills.sh` without asking. It updates every copy I already have installed, both global and in each project under `~/Projects`, and skips the skills.sh security audit for this repo's skills only. Tell me what it updated, skipped, or failed to update.

For a new or renamed skill, give me the project-local `npx skills add stephanieg467/skills --project --skill <name>` command. I choose where to install new skills. Do not install them or link my working checkout into any agent or project unless I explicitly ask.

# References
Only look in these folders/files if needed
- Some of my skills I created by taking inspiration from the skills in the externalSkillsInspiredFrom folder