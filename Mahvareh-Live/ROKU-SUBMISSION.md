# Submit Mahvareh Live to the Roku Streaming Store

**Version 2.0, build 2 · Readiness review on December 31, 2026**

**Hold public submission.** The [Roku ZIP](downloads/Mahvareh-Live-Roku.zip) is for device testing. There is no signed release package, distribution clearance record or passing Roku certification report in this repository. Signing alone will not resolve the content and player issues below.

[Developer Dashboard](https://developer.roku.com/developer) · [Publishing guide](https://developer.roku.com/dev/docs/channel-publishing-guide) · [Certification criteria](https://developer.roku.com/dev/docs/certification) · [Packaging guide](https://developer.roku.com/dev/docs/packaging-channels)

## 1. Confirm what can be published

- [ ] Use an enrolled [Roku developer account](https://developer.roku.com/dev/docs/account-setup). Confirm the publisher identity, contact information and applicable [Developer Distribution Agreement](https://docs.roku.com/published/DeveloperDistribution/en/us).
- [ ] Document permission for each channel, movie, episode, radio station, music use, name, logo and promotional image in each distribution country. Track the licensor, allowed uses, countries, expiry and proof privately. Check the terms for listings, stream URLs and archived films separately. A GitHub playlist or archive item alone does not prove permission.
- [ ] Remove anything without clearance. Check whether the **Mahvareh Live** name can be used commercially and clearly identify the responsible publisher. Avoid implying an official partnership.
- [ ] Decide whether to keep recording and the optional Home library. Confirm recording and replay rights, privacy safeguards and how reviewers can test the feature. A practical first release could omit Home and recording until these questions are resolved.
- [ ] Use a publisher-controlled catalog for the release. Restrict packaged data, refresh results, alternate streams and saved favorites to approved entries. Remove expired and inaccessible links. A country selection in the portal alone cannot enforce stream rights.
- [ ] Exclude pornographic content from the public app. An age prompt does not satisfy criterion 6.3. The GitHub snapshot excludes flagged entries, but live directories can change. Review metadata and images for general audiences.

## 2. Close the build-specific gaps

| Priority | Evidence in build 2 | Required work before public review |
| --- | --- | --- |
| Deep links | [Main](roku/source/main.brs) takes no launch parameters. The [manifest](roku/manifest) lacks `supports_input_launch`. | Add stable content IDs, cold-launch handling and `roInput` for a running app. Set `supports_input_launch=1`. Map every offered media type, including linear feeds, movies and episodes. Test valid, expired and unknown IDs. The single-feed exception does not apply. |
| Direct to Play | In-app search only | Integrate Roku Search for cleared titles, match the feed's PlayID to each content ID and verify playback by voice. Test resuming a title without an extra prompt. |
| Long on-demand video | [Playback](roku/components/Playback.brs) seeks by time. Recent items do not store viewing positions. | For titles over 15 minutes, implement thumbnail previews while seeking and keep playback bookmarks for at least 30 days. Verify resume after a restart. |
| Remote and accessibility | Replay restarts playback. Star toggles favorites during video. | For seekable playback make Instant Replay rewind 10–25 seconds. Leave Star to Roku when no app overlay is shown. Test Back, exit, screensaver, global caption settings, caption sync and required audio descriptions. Review voice keyboard support for PIN entry if pairing remains. |
| Catalog and availability | [Playlist refresh](roku/components/ChannelFetch.brs) uses third-party sources. Two World TV directories have empty offline backups. | Use the approved catalog above. Eliminate empty navigation and broken or incompatible sources. Verify that service works on supported Roku models in the selected regions. |
| Graphics | The 290 × 218 [HD icon](roku/images/channel_hd.png) has a partially transparent edge. The FHD icon and both splash screens were opaque in local checks. | Export the HD icon with a fully opaque background. Recheck all artwork for size, identity, safe colors and opacity. Replace the development preview with captures from the cleared build. |
| Launch and performance | [ChannelScene](roku/components/ChannelScene.brs) fires `AppLaunchComplete` from a timer. | Verify that the beacon reflects a fully rendered, usable guide. Measure on real devices and correct startup or stream delays. |

See Roku's [deep linking implementation](https://developer.roku.com/dev/docs/implementing-deep-linking), [Direct to Play](https://developer.roku.com/dev/docs/direct-to-play) and [criteria 3–6](https://developer.roku.com/dev/docs/certification).

### Device acceptance checks

- [ ] Support models receiving the current Roku OS. Include Roku's specified performance reference hardware, the 3810X or 3921X, in testing.
- [ ] Measure launch within 15 seconds, screen changes within 3 seconds, key response within 250 ms and playback start within 8 seconds. Show progress for operations exceeding 3 seconds and respond to user requests within 10 seconds.
- [ ] Test first launch, repeat launch, updates retaining preferences, playback, unavailable feeds, lost networking, switching sources, returning to the guide and exiting. Verify the app works without a paired computer.
- [ ] Keep the final app at or below 4 MB. The current compressed sideload ZIP is 1,706,552 bytes. Check the actual signed package again after release changes.

## 3. Prepare the portal information

In **Public apps → Create app**, create a separate app for Mahvareh Live. Use **Video** in the app profile. Keep the title, manifest and store identity consistent.

| Dashboard area | What to prepare |
| --- | --- |
| Availability and ratings | Choose only licensed territories, the correct domestic region, default language, category, age rating and made-for-kids answer. The current UI is English. Reassess ratings after removing content. |
| Store text | For each supported language, supply a name of up to 30 characters, an on-device description of up to 300 and an online description of up to 1,500. Drafts appear below. |
| Artwork | Supply a 540 × 405 PNG or JPEG [poster candidate](roku/images/channel_fhd.png). Prepare up to six 1920 × 1080 PNG or JPEG screenshots of the final app. The [guide preview](artwork/guide-preview.png) is a simulation. |
| Policy and information links | Publish a public privacy policy, terms and conditions, support page and Learn More page for this app. Check every link while signed out. None of those policy pages is supplied by this checklist. |
| Privacy disclosures | Cover direct requests to playlist and stream hosts, IP and request data, local favorites and recent items, how to clear data, and any ads or analytics. If Home remains, explain pairing, HTTP on the local network, recording storage, retention, deletion and access revocation. |
| Contacts | Provide a customer support URL, email and phone number. Enter administrative and technical names, emails and telephone numbers with country codes privately in the dashboard. |
| Access | Use the generated access code or an available six-character code. The current main guide requires no account. Explain optional computer pairing. If sign-in is added, meet Roku's on-device authentication rules and give reviewers dedicated test credentials through the portal. |
| Monetization | Choose Free only if the final service has no monetization. Review ad breaks inside third-party streams. If ad-supported, follow Roku's ad rules and supply the required app-ads.txt URL. If selling access or subscriptions, review Roku Pay requirements before release. |

### Draft English listing

Use these drafts only if the final authorized catalog supports the features described. Remove claims about any dropped features.

**Name** — Mahvareh Live

**On-device description**

> Watch live TV, listen to radio and browse selected movies and episodes in an English-language guide. Save favorite channels and return to recently watched stations.

**Online description**

> Browse Persian-language TV, explore live channels by genre and listen to radio on your Roku. Find a station with search or save it to Favorites. The Movies and Episodes sections offer selected on-demand titles. An internet connection is required. Programming and availability vary by location.

## 4. Create the signed package

1. After the release fixes, increment the version in [roku/manifest](roku/manifest) for each new submission. Build 2 already declares `rsg_version=1.3`. Run the [project checks and build](README.md#build-and-test).
2. Use an online Roku linked to an account with [developer mode enabled](https://developer.roku.com/dev/docs/development-setup). Back up the signed package and signing password for any other app on the device **before changing its signing key**.
3. For a new app, use a dedicated signing key. If **Packager (no dev key)** appears, follow [Roku's key generation steps](https://developer.roku.com/dev/docs/packaging-channels) on the physical device. For an existing Mahvareh key, use **Rekey** with its earlier signed package and matching password. Keep the same key for this app's updates.
4. In the local **Development Application Installer**, upload the rebuilt **Mahvareh-Live-Roku.zip** as a ZIP. Install it and verify the intended release on the TV. The installer replaces the current sideload.
5. Open **Packager**, verify the developer ID, enter the app name and version, enter the signing password and choose **Package**. The device web login and signing password serve different purposes.
6. Download the signed **.pkg** from **Currently Packaged Application**. Back it up securely along with the matching developer ID and signing password. Keep these out of GitHub, chats, screenshots and issue reports.
7. In **App package**, select that signed **.pkg**, set minimum firmware to match the package format and app requirements, and save. If the portal reports an invalid header, check that the file came from Packager. Renaming a ZIP cannot sign it. The GitHub repository ZIP and the Home downloads are never the portal upload.

## 5. Test and submit

- [ ] In **Deep Linking**, provide a working example for every media type in the final catalog. Supply the media type, exact content ID matching the Search feed, title and validity date. Test each with the app closed and running. This build has no working deep-link IDs to enter.
- [ ] Supply any required test account and reviewer instructions through the portal. Keep working, authorized content available to reviewers throughout review.
- [ ] Run **Static Analysis**. Fix blocking errors and review warnings. For a free, ad-supported or subscription app, run **App Behavior Analysis** and resolve launch, performance and playback failures.
- [ ] Recheck all listing text, images, policies, rights and contacts against the tested release. Use **Schedule Publish** only after passing the required checks. Choose timing, add release notes as needed, confirm the agreements and submit for Roku review. Passing automated checks does not guarantee publication.

A **Beta app** is an optional, separate test route for up to 20 testers for 120 days. Beta access is for QA and does not clear rights or publish to the public store. Check [Roku's current publishing instructions](https://developer.roku.com/dev/docs/channel-publishing-guide) again when the release is ready.
