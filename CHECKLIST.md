# CornerStreams School Results: Build Checklist

How to read this list:
- [ ] means not done yet
- [x] means done
- (verified) means we tested it and it works
- (complete) means it's done, verified, and saved to GitHub

## Phase 0: Setup
- [x] Flutter installed and runs in Chrome (complete)
- [x] App opened on the Redmi 13C phone (verified)
- [x] Git and GitHub repo connected (complete)
- [x] Landing page files in the `website` folder (complete, placeholder testimonials and email still to replace)

## Phase 1: Scoring core
- [x] Subject total: CAs plus exam (complete, tests pass)
- [x] Grade bands: Smith Care scheme (complete, tests pass)
- [x] Term percentage, session average and promotion (complete, tests pass)

## Phase 2: Backend (Supabase)
- [x] Project created (complete)
- [x] Database tables created (complete)
- [x] Schools kept apart: a teacher sees only their school (verified)
- [x] Only admins change classes, students and subjects (verified)
- [x] Class teacher drafts comments, principal approves (complete)
- [x] Colour columns on schools (complete)
- [x] Logo storage and rules (complete)
- [x] Class levels: Primary School Education, JSS, SSS (verified)
- [x] Subjects linked to one class each (verified)
- [x] Grade bands table, set per level and per school (verified)
- [ ] Audit log: a row for every score and comment change
- [ ] Publish and lock results (edge function)
- [ ] Printed result PDF with QR code (edge function)
- [ ] One-year deletion job

## Phase 3: Offline storage
- [ ] Local database on the phone (Drift and SQLCipher)
- [ ] Scores save with no internet
- [ ] Sync when online
- [ ] Conflicts kept and flagged for review

## Phase 4: App screens
### Sign-in and access
- [x] Landing screen (verified)
- [x] Teacher sign-in with school code, teacher ID and login code (verified)
- [x] Admin sign-in (verified)
- [x] Home screen after sign-in (verified)
- [x] Sign out testeds
- [ ] Each role sees its own screens

### School setup (onboarding)
- [x] Register a school from the app (verified)
- [x] School name and colours saved (verified)
- [x] Colours: hex codes, live preview, readability check (verified)
- [x] Logo upload (verified)
- [x] Suggest colours from logo (verified)
- [x] Logo and colours still there after restart
- [x] Classes with a name and a level: Primary School Education, JSS, SSS (verified)
- [x] Subjects for each class (verified)
  - [x] Add a subject with its exam split, 0 for no practical (verified)
  - [x] Choose from the NERDC list, and add your own subjects (verified)
  - [x] Download the Excel template for one level, with only saved subjects (verified)
  - [x] Upload the filled template: strict, through a secure server function
  - [x] Edit a subject's split (blocked once it has scores)
  - [ ] Subjects with scores are locked
- [ ] Teacher accounts, assigned to classes and subjects (needs a server function)
- [x] Grade bands for each level, set by the school (verified)
- [ ] Comment bank: remarks for each grade band
- [ ] Admin note and "I agree" tick before publishing
- [ ] Finish setup and go to Home

### Main dashboard
- [ ] Edit classes from the dashboard
- [ ] Edit subjects from the dashboard

### Teacher screens
- [ ] Pick a class and subject
- [ ] Enter CA and exam scores, with totals updating
- [ ] Write or pick a comment
- [ ] Send for approval

### Principal and class teacher screens
- [ ] Principal approves comments and scores
- [ ] Class teacher sees the full class report

## Phase 5: Result sheets
- [ ] Sheet uses the school's colours and logo
- [ ] Printed PDF with QR code
- [ ] QR code opens the full result

## Phase 6: CornerStreams admin console
- [ ] Register and set up a school without touching the database

## Phase 7: Pilot
- [ ] Smith Care College, first term (free)
- [ ] Pricing and Paystack (from January)

## Later
- [ ] PRD and TRD
- [ ] Final visual design
- [ ] Real testimonials and contact email on the landing page
- [ ] Privacy page statement on subject lists and uploads (with the landing page)
- [ ] Student language choice: each student picks one language
- [ ] Class dashboard: half-term and full-term reports, students ranked by a school-chosen basis
- [ ] Analysis screen: whole-class and student min and max, with queries and metrics