# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Stack
Delegated: Sagegrouse and Astro, built to static files and served by a Cloudflare Worker with static assets. Three.js draws the live characters. The app itself is Swift and Metal; this file covers the website in `site/`.

## Users
Two groups, confirmed by Don Albrecht on 2027-01-02:

- People who have never made a 3D model. They need a first success before any vocabulary.
- People who already model, or who know Dust3D. They want to dive straight in, find how this app does a thing they already understand, and take a file apart.

## Product Purpose
Mote3D is a 3D modeling app for macOS. A person draws a creature as connected nodes, each with a size, and the app builds a solid model around them. The model can then be textured, rigged, animated and exported. The site succeeds when a first-time modeler finishes one creature, and when an experienced modeler knows within a minute whether the app suits their work.

## Positioning
The model grows out of connected dots. Moving or resizing a dot reshapes the solid body around it.

## Capabilities and Constraints
- Nodes with position and radius, joined by edges, edited in Front and Side views beside a live 3D preview.
- Parts, components, mirroring, cut faces, hollow parts, colors, color images and surface finish.
- Reference images, including a composer for front and side pictures.
- Seven rig families: biped, quadruped, bird, fish, insect, snake and spider. Animations preview in the app.
- Opens and saves `.ds3`. Exports GLB, FBX and OBJ. Imports a GLB into a part.
- Needs macOS 14 or later. An iPadOS release is a goal in Don's project note; no iPad app exists in the code.
- No version has been released. A DMG can be built for Apple Silicon and Intel, but it has never been signed with a Developer ID or notarized.

## Brand Commitments
- The name Mote3D.
- A cast of four characters: a cockatoo, a camel, a blobby alien and a cute pink dragon.
- The site is fun and 3D first, with Blender-made sets and live characters.
- Recordings and demo videos show the real app.
- Two sets of tutorials: one for first-time modelers and one for people who want to dive in.
- Mote3D began as a fork of Dust3D by Jeremy HU and contributors, is MIT licensed, and is not affiliated with the Dust3D project. The site says so.

## Evidence on Hand
The app, its editor guide, and seven sample animals in `Tests/Dust3DKitTests/Fixtures/AnimationFamilies`, MIT licensed. There are no users, reviews, press or benchmarks, and none may be invented.

## Product Principles
1. Let people make something before explaining it.
2. Every character on the site is a real Mote3D file that visitors can open.
3. Recordings show the app as it is.
4. Say plainly what is not ready.
5. No tracking, no sign-up, no urgency.

## Accessibility & Inclusion
WCAG 2.2 AA. Everything draggable also works by keyboard and by tapping. Every video has a text equivalent and a pause control. Movement stops for people who ask for reduced motion.
