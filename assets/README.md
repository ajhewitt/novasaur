# Assets

Pictures, pages and print files that show or explain the Novasaur, together with the sources they are made from.

| Folder | For |
|---|---|
| `website/` | [solidstatemachines.com](https://solidstatemachines.com) |
| `presentations/` | Slides, and what goes with a talk |
| `assembly-guide/` | Photos and drawings for building the board |
| `user-guide/` | Pictures for using the machine |
| `games/` | A folder for each game: box, artwork, screenshots |

Git keeps no empty folders, so each one appears with its first file. So far there is [the box of Pest Ctrl](games/pest-ctrl/README.md). It is also the example for the others.

## What belongs into a folder

The box shows how it is meant:

- **A README** that starts with the finished pictures and says how to make them again.
- **The layout as a web page** (`box.html`, `box.css`). An inch is 96 pixels, so the same file works on a screen and in print. The words in it are text that can be changed, searched and translated.
- **A script** that turns the page into pictures and PDFs for printing (`build.js`). They go to `build/output`, which git ignores. Only the few that a README shows are kept here.
- **The parts**: pictures in `images`, with a transparent background where that makes sense, and typefaces in `fonts` with their license.
- **The sources of the pictures**, if they are code. The cover, the logo and the portraits are 3D scenes in Python (`scene`).

Print sheets, raw photos and other large files stay out. Git never forgets them, and everyone who clones the firmware would get them, too.

## License

The license of this repository is for the scripts and the pages. The finished pictures, the logos and the names Novasaur and Pest Ctrl are not under it, they belong to Solid State Machines LLC. The typefaces have their own license beside them.
