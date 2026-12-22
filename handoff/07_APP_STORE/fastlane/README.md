# fastlane folder

`metadata/en-US` holds every store text as fastlane's `deliver` reads it. The six pictures are in `../screenshots/en-US`. Fill the files that say OWNER-TO-FILL, then on a Mac, from this folder: `fastlane deliver --skip_binary_upload --metadata_path ./metadata --screenshots_path ../screenshots`. It needs your own App Store Connect sign-in. You can also ignore this folder and paste the texts from `listing.md` by hand.

`drafts-not-checked` holds names, subtitles and keywords in five languages, drafted by a machine. They are outside `metadata` so they cannot be uploaded by accident. Move a folder over only after a native speaker has checked it. Then add a description too.
