# School Results build handover

2027-01-01 ·

School Results is a Flutter app with a Supabase backend that lets Nigerian schools set up, enter scores, vet, approve and publish term results. This document holds everything needed to continue the build on another account.

## PRD

School Results lets a Nigerian school set itself up, enter term scores, vet them, approve them and publish result sheets. Each child gets a result sheet in the school’s own colours, with a QR code.

**Problem:** schools build term results by hand, with paper and separate checks.

**Goals for version 1**

- Schools register themselves, accept the terms, and set up classes, subjects, staff, students and grade bands.
- Subject teachers enter scores for their own subjects. Scores are vetted and approved before they are published.
- Each child gets a half-term and a full-term result sheet, with a remark for each grade band.
- Each class has results, positions and broadsheets for each term and for the full session.

**Out of scope for version 1:** a parent view. The pass-rate metric waits until a school sets its own pass mark.

**Roles**

| Role | What they do |
|---|---|
| School admin (Main Admin, the school’s IT person) | Sets up the school, vets results, checks history and publishes. Sees all results in the school, view only. |
| Principal (Super Admin) | Approves results and staff changes. Cannot change scores. |
| Vice principal | Approves when the principal is away. |
| Class teacher | Sees the class’s scores and gets the full class report. |
| Subject teacher | Enters and uploads scores for assigned subjects only. |
| SME teacher | Vets results for a subject and can flag a student. |
| CornerStreams support (Corner Admin) | Sees school status and support requests only. Never sees results, student data or logins. |

**Platforms:** Android and iOS first, then web. Built and tested on Windows, with a Redmi 13C over USB.

**Pilot:** a free pilot at Smith Care College for its first term.

## TRD

The app is a Flutter client on a Supabase backend. Data, sign-in, file storage and server functions all run on Supabase.

**Stack**

| Part | Used for |
|---|---|
| Flutter (Material 3) | The app, for Android, iOS and web |
| Supabase Postgres | Schools, staff, students, scores, reports, functions |
| Supabase Auth | Admin and teacher sign-in |
| Supabase Storage | The school-logos bucket |
| Supabase Edge Functions (Deno) | Staff batch creation and staff single add |
| Packages | supabase_flutter, excel 4.0.6, archive 3.6.1, file_picker, file_saver, pdf, printing, flutter_localizations |

**Project**

- GitHub repo: Creative-Toyin/school-results, branch main.
- Local copy on the Windows PC: Desktop\School\school-results.
- Entry point: lib/main.dart. It starts Supabase, then runs CornerStreamsApp (MaterialApp with AppTheme.light() and the Material and Widgets localization delegates).

**Login model**

- Teacher sign-in: school code, Teacher ID and login code. The email behind it is staffid@schoolcode.cornerstreams.app, in lower case, and the password is the login code.
- School admin: email and password, set at first registration. A reset is done only by CornerStreams support.

**Main database tables**

- schools: id, name, code, logo_path, colours, terms_version, terms_accepted_at, setup_completed_at, account_status, last_active_at, open_report, half_term_factor, address, phone, contact_email, allow_multiple_roles (default false).
- school_members: user_id, school_id, role, staff_id, full_name. One row per role. The primary key is user_id, school_id and role.
- scores: the term is stored as ‘first’. Older scores are in scores_old.
- teacher_reports, school_terms, and a backup table school_members_backup, made before the multi-role change.

**Database functions (security definer)**

- Access checks: has_role(school, role) and is_member(school).
- Terms and reports: admin_term_gate, admin_set_full_term_open, admin_results_rows(term), teacher_home, submit_teacher_report, teacher_report_view.
- Scores: save_score, upload_scores, get_score_sheet.
- Review: principal functions, raise_report_flag, resolve_report_flag, report_flags_list, my_vetting_list.
- Setup: apply_assignment_list, admin_apply_default_grade_bands, record_school_activity.
- Roles: admin_set_multiple_roles(school, on) and set_staff_roles(school, staff_id, roles[]).

**Edge Functions**

- create-staff-batch: deployed with Verify JWT OFF. Admin only. Checks every row first, then creates all logins, and undoes them if anything fails. Same-name check returns a list unless the admin confirms. Blank Teacher IDs become school code + t + two digits.
- create-staff: single add, deployed on Supabase only and not in the repo.
- The service role key stays on the server. Never put it in the app or the repo.

**Security rules**

- School isolation is a hard rule. Row-level security lets members read only their own school’s scores, teacher reports and terms.
- Every score change and comment approval is written to the audit log.
- Planned for the offline version: an encrypted on-device database with the key in Android Keystore or iOS Keychain. HTTPS with TLS 1.2 or later. Encryption at rest on the server. Passwords and login codes hashed with bcrypt or argon2.

**Technical notes**

- The excel package cannot add dropdowns, so lib/screens/xlsx_dropdown.dart adds the Role dropdown by editing the file’s XML.
- Where a user may have several roles, lookups use .limit(1) before .single().
- After a code change, restart fully (Shift + F5, then F5). Hot reload can keep old code running.

## UI

The app uses the CornerStreams theme: navy, blue, green and lime, with the CornerStreams CS logo. School colours appear only on result sheets and printed login sheets. The logo and colours stay the same across the app.

**Screens, in the order a school meets them**

| Screen | Who | What it does |
|---|---|---|
| Landing and welcome | Everyone | Hero with flat shapes and a bold headline, then a rounded white sheet with pill-shaped fields and a large button. |
| Sign in | Admin, teacher | Admin: email and password. Teacher: school code, Teacher ID and login code. Forgot password explains that support resets it. |
| Register | School admin | School details, verified admin email or phone, backup contact, and the terms tick (recorded with date and version). |
| Onboarding | School admin | Short steps: register, admin sign-in, terms, school name. |
| Admin home | School admin | Setup progress, the setup checklist, Reports (Half term, Full term), Report reviews and publish, Terms and reports, and Setup templates (Excel). |
| Finish setup | School admin | Six required steps ticked, then the terms tick. Sets setup as finished. |
| Report comments | School admin | Half term comments and Full term comments, one upload for each. |
| Classes, Subjects, Staff, Assignments, Students, Grade bands | School admin | One screen per setup section. Each has an Excel template and a strict upload. |
| Staff | School admin | Add one teacher, or add many from Excel. Roles switch, Change roles, Reset code. |
| Teacher home and score entry | Subject teacher | Pick a subject first, then the Half term or Full term report. Download and upload the score sheet. |
| Student detail | Admin, class teacher | Table with CA 1 to 4, total CA, exam, total, grade and remarks. |
| Results | Admin, principal, SME | A bottom tab. One open report at a time. Vetting, flags, approval and publish. |
| Charts and class summary | Admin | Subject averages, score spread and class summary. |
| Audit log | Admin | Read only, with a filter sheet. |

**Look and feel rules**

- Cards have rounded corners (18) with a light border.
- Buttons press down slightly when tapped (PressScale).
- Screens fade and slide in on entry.
- Design work for result sheets comes last. The result sheet layout is: school header, bio-data, subject table, summary strip, affective and psychomotor ratings, grade key, and remarks footer.

**Design rules still to follow**

- Score grids stay compact.
- Teachers see only the open report and the active term.
- Notifications: receipts, flags, login receipts without codes, reports and approvals. Filter icon opens a bottom sheet.

## Specification

These are the rules the app must follow. Each school sets its own values during setup.

**Result frame**

- Each school sets how many CAs it has, the maximum for each CA, and the exam maximum. Every frame adds up to 100.
- Frames can differ by level, and each class can have its own frame.
- Full term total (100) = half-term CAs (10) + other CAs (10) + exam (80) in the Smith Care example.
- Exam split: objective, theory and practical, set per school and per subject. Non-practical subjects set practical to 0. The three parts add up to the exam maximum.
- Half term: the total is out of 10 (CA 1 + CA 2). The printed half-term score is the total multiplied by the school’s factor (4 in the example, so 10 × 4 = 40). The printed 40 is separate from the total.

**Grades and remarks**

- Grade bands are set per level, during onboarding.
- Smith Care College example: A1 75 to 100 (Excellent), B2 70 to 74 (Very good), B3 65 to 69 (Good), C4 60 to 64 (Credit), C5 55 to 59 (Credit), C6 50 to 54 (Credit), D7 45 to 49 (Pass), E8 40 to 44 (Fair), F9 0 to 39 (Fail).
- A2 is optional. Each school sends a remark for every band it uses.
- Half-term bands are a separate scale out of 40 for each level.
- Session percentage = sum of the child’s term percentages ÷ 3, counting only terms with results. The pass mark is the school’s own.

**Terms and reports**

- Terms: First Term, Second Term, Third Term.
- Only the active term is open to teachers. Other terms stay locked.
- The admin has one results report open at a time: half term or full term.
- Full term opens by an admin switch. The app blocks it unless every half-term report is approved and has no open flags.
- Full-term totals show Pending until CA 3 and 4 and the exam are entered. Pending rows are left out of averages.
- Session average = mean of the three term totals. The third term uses the first, second and third term grades to decide promotion or graduation against the school’s threshold.

**Student sheet**

- Columns in order: Surname, First name, Middle name, Admission number, Class, Age, Gender (Male or Female), Height in cm (25 to 250), Weight in kg (5 to 200), NLIN.
- NLIN is required for all three levels. Store NLIN only, not NIN.
- Every field is required. One bad row stops the whole upload.

**Class, subject and assignment uploads**

- Levels: Primary School Education (Primary 1 to 6), JSS (1 to 3), SSS (1 to 3).
- Class names are free text. Each school can use its own names.
- Subjects: built-in lists follow the NERDC curriculum. Each school can add its own. Subject upload only updates exam splits. It never adds, removes or renames subjects. Subjects with scores are locked.
- Assignment sheet: one row per teacher, class and subject. The upload replaces the whole assignment list.
- Uploads are strict: every row is checked first, and nothing is saved if any row fails.

**Comment bank**

- One sheet per report type, with columns Level, Report, Grade band and Comment.
- Each upload replaces the saved comments for the report types in that sheet.
- Teachers pick a comment from the school’s bank, or type one from it.

**Scores**

- A subject teacher can change only the scores of subjects assigned to them.
- Every score change is recorded and flagged. Offline, both versions of a conflicting score are kept and the class teacher or admin picks the correct one.
- Score sheet columns: CA 1 to CA 4 and Exam, for the open report.

**Approval and publishing**

- Order: principal first. Vice principal when the principal is away. School admin only when neither is available. The principal and vice principal can act at the same time, and whichever acts first counts.
- Approval is refused while a report has open flags. Message: “This report has open flags. Resolve them first.”
- Every approval is logged with who approved it.
- The principal can send a result back to SME teachers for changes.
- The admin publishes only after the principal has approved. Publishing locks the results. The admin unlocks them with a password.

**SME vetting and flags**

- SME checks: scores on the sheet, comments, age and student profile, and whether the comment matches the percentage.
- Hold the class for: a wrong score, a wrong total or percentage, a wrong grade band, or a comment that does not match the score.
- Do not hold for: a typo in a name, or a small slip in age, height or weight.
- Each flag has a short note saying what was found. The flag goes to the class teacher, the subject teacher and the principal.

**Deadlines and retention**

- CA submission deadlines from 2026/2027: first term in January, second term in April, third term in August. A submitted CA record cannot be altered by the school.
- Records are kept for one year at most, then deleted. Broadsheets are kept longer, as the terms set out. Schools are warned before any deletion.
- A school is inactive after 180 days without activity.

**Staff and logins**

- Teacher login: school code, Teacher ID and login code. The Teacher ID check is case-sensitive; the app currently accepts the lower-case ID typed by the admin.
- A login sheet is printed when each staff member is created.
- A lost code is replaced with the Reset code button. That makes a new code and a new sheet, and it is logged.
- School admin passwords are reset only by CornerStreams support, and each reset is logged.
- Changes by the Main Admin (school IT person) need principal approval, including adding or removing staff.

**Registration and pricing**

- Schools register themselves. CornerStreams does not create school records or send admin invites.
- Pricing is open and free for schools for now. Payments through Paystack come later.
- The terms are a Nigerian-style draft. They need a lawyer’s review before real schools use them.

## Completed builds

A build is listed here when the code is written and the user has tested it on the app.

| Build | What it does | Status |
|---|---|---|
| Sign-in and onboarding | Register, admin sign-in, terms, school name. Finish setup screen with six required steps and the terms tick. | Tested |
| Setup progress on Home | Shows the setup steps and sets the school as finished. | Tested |
| Staff Excel template | Download with the Role dropdown, upload, Teacher IDs filled automatically (school code + t + two digits), same-name check, login codes box with Print and Download PDF. | Tested (4 teachers created) |
| Teacher login sheet | Printed PDF with school name, colours, logo and one login code, shown once. | Tested |
| Reset code | Makes a new code and a new sheet, and logs the change. | Built |
| Assignment upload | Replaces the whole assignment list. Teacher ID typed in lower case works. | Tested |
| Score entry | Subject first, then the Half term or Full term report. | Tested |
| Half-term report and submit | Teacher submits the half-term report for vetting. | Tested (2026-12-21) |
| Vetting and flags | Principal assigns a vetter. SME vets and raises a flag. Flags are resolved. | Tested (2026-12-21) |
| Approval rule | Approval is refused while a report has open flags. | Tested (2026-12-21) |
| Publish | Admin publishes after approval. | Tested (2026-12-21) |
| Terms and reports | Active term and the open report on the admin home. | Tested |
| Score sheet download and upload | Teacher downloads the Scores sheet, fills CA 1 to 4 and Exam, and uploads it through upload_scores. Bad values are refused with nothing saved. | Tested (4 scores saved) |
| CA 3 and CA 4 | Stored separately in the database, the save function, the score sheet and the results function. | Tested |
| Full-term switch | Admin opens full term. Blocked unless every half-term report is approved with no open flags. | Tested both ways |
| Full-term scores | Save correctly. Totals show Pending until CA 3, CA 4 and the exam are in. | Tested |
| Charts page | Subject averages and score spread. | Tested |
| Student detail table | CA 1 to 4, total CA, exam, total, grade and remarks. | Pending test |
| Half-term bands (testf, JSS) | A1 35 Excellent, B2 30 Very Good, B3 26 Good, C4 24 Credit, C5 22 Credit, C6 20 Credit, D7 18 Pass, E8 16 Fair, F9 0 Fail. | Set in test data |
| Multi-role, stage 1 (database) | school_members primary key is user_id, school_id and role. allow_multiple_roles added to schools (default off). Functions admin_set_multiple_roles and set_staff_roles added. | Run in Supabase, checks partly confirmed |
| Multi-role, stage 2 (upload) | Upload groups rows by Teacher ID. Refuses duplicates while the setting is off. | Pushed (commit 2ed9d20), test A next |
| Multi-role, stage 3 (Staff screen) | Roles switch, Change roles button, grouped staff list. | Pushed (commit 4732377), not tested yet |
| Clean-up | Localization fix (commit 8f7e4ee). Stray material_ui package line removed (commit 6b8edfc). | Pushed |

**Repo commits for the staff work:** b0afae1, 30dcca3, 8db6f26, 04a1c30, bcc1256, 51789a2, a33f2d5, fb409cf, 2ed9d20, 8f7e4ee, 4732377 and 6b8edfc.

## Details

This section lists the accounts, places and commands needed to pick the build up again. Passwords and login codes are not written here. Use a new login sheet or the Reset code button to get a code.

**Accounts and places**

| Item | Value |
|---|---|
| GitHub repo | Creative-Toyin/school-results, branch main |
| Older repo on the PC | theMervyndean (origin). Not used for new work. |
| Supabase project URL | https://fdkvjzevcyyrqvcazwkc.supabase.co |
| Publishable key | In lib/main.dart, which is in the repo |
| Service role key | In Supabase only. Never put it in the app or the repo. |
| Local folder (Windows) | Desktop\School\school-results |
| Build tracker sheet | https://claude.ai/artifact/6oHxTV5cawqRpmWTdAzivy |

**Test data**

| School | Code and ID | Notes |
|---|---|---|
| testa | 11111111-1111-1111-1111-111111111111 | Teacher IDs testat01 to testat08 and admin accounts. Duplicates testat05 to testat08 may need deleting. |
| testf | 7739233c-28b1-4933-a73b-f0ade8f6d409 | Test Principal PRN-001, teacher t001 and t002. Teacher t001 is the test teacher login. |
| Test teacher for multi-role | testa, mtest01 (Mary Test) | Delete the sign-in user in Supabase Authentication before repeating the test. |

- Names and details in test data are random. No real student records are used.
- The Kembos College sample has been removed. The Smith Care College sample replaces it for layout and data only.

**Commands used on the PC (VS Code terminal)**

- Update the code: git --no-pager pull newaccount main
- Clean the build: flutter clean, then flutter pub get
- Restart the app fully: Shift + F5, then F5
- Check for a stray import: findstr /s /i /n “material_ui” lib*.dart (should print nothing)
- Restart the Dart analysis: Ctrl + Shift + P, then Dart: Restart Analysis Server
- Use --no-pager with git, or the help screen opens and traps the keys.

**Known causes of errors**

- Many red errors in the Problems panel that mention Deno come from the supabase folder. They do not affect the app.
- “Failed to fetch” in Chrome during a staff upload: the Edge Function is missing, or Verify JWT is on.
- A MaterialLocalizations error: the app is running an old build, or a second MaterialApp exists. Do a full clean restart.
- ThemeData errors: a file still imports material_ui. The correct import is package:flutter/material.dart.
- Running the wrong file: VS Code can run a plugin example file. Open lib\main.dart before pressing F5.

**Working agreement**

- Claude makes code changes and runs git commands. The user tests the app and gives directions.
- Steps are given one at a time, in plain words, with the expected result.
- Finished work is pushed to GitHub.

## Incomplete builds

Listed in build order. Each item needs a build, then a user test, then a push to GitHub.

| # | Phase | Item | Notes |
|---|---|---|---|
| 1 | 2 | Multi-role tests A to C | Test A (switch off, duplicate rows refused). Test B (switch on). Test C (upload, one card per teacher). |
| 2 | 2 | Multi-role stage 3 tests | Change roles, refusal when the switch is off, no roles refused, teacher sign-in as mtest01. |
| 3 | 2 | Stage 1 database checks | Three checks not yet pasted: school_members row count, backup row count, primary key definition. |
| 4 | 2 | Multi-role routing | The home screen and the principal review screen still read one role per person with .limit(1). A teacher with several roles may route to the wrong screen. |
| 5 | 2 | Clean up test accounts | Delete duplicate testa accounts testat05 to testat08, and the mtest01 sign-in user after testing. |
| 6 | 4 | Classes Excel template | Read-first screen and tick, template, strict upload, columns exactly as on the Classes screen. |
| 7 | 4 | Subjects Excel template | Same pattern. Upload only updates exam splits and never adds, removes or renames subjects. |
| 8 | 4 | Assignments Excel template | Same pattern. One row per teacher, class and subject. Upload replaces the whole list. |
| 9 | 4 | Students Excel template | Same pattern. Every field required, NLIN included. A bad row stops the upload. |
| 10 | 4 | Grade bands Excel template | Same pattern, per level. |
| 11 | 5 | Student detail test | CA 1 to 4, total CA, exam, total, grade and remarks. Not yet tested. |
| 12 | 5 | Full-term tests | Full-term scores and totals with Pending, with the averages left out. |
| 13 | 6 | Home checklist per class | The Home screen checks the whole school for Subjects and Assignments. It must check each class, as the admin banner does. |
| 14 | 6 | Live admin dashboard | “First term · Half term open” and “Hello, Admin” are fixed words. They must come from live data. |
| 15 | 6 | Admin view-only score download | Not built. The admin downloads and views scores, and does not upload them. |
| 16 | 6 | Term picker | Not built. |
| 17 | 6 | Student broadsheet tab | Not built. Student results across terms. |
| 18 | 6 | Teacher dashboard | Not built. The score sheet button is temporarily on the subject screen and moves here later. |
| 19 | 6 | Results analytics | Metric cards, grade distribution, subject averages, score spread, half vs full, pass or fail donut. Charts page is partly done. |
| 20 | 6 | Test data for testf and testa | testf has JSS grade bands only. SSS half-term bands are still to add. The comment bank is empty. |
| 21 | 6 | Clean-up | Delete lib\screens\corner_console_service.dart. Remove the duplicate “Nothing was saved” text. |
| 22 | 7 | Class broadsheet | Students, subjects, totals, average, percentage and position. Four broadsheets: First, Second, Third and Full. |
| 23 | 7 | Student broadsheet across terms | Third-term average = (1st + 2nd + 3rd) ÷ 3. |
| 24 | 7 | Grades and remarks on reports | Remarks come from each term’s percentage. |
| 25 | 7 | Class results and positions | Ties share a position. |
| 26 | 7 | Top 10, lowest and needs-attention lists | Needed for the January 14 pilot. |
| 27 | 9 | Corner Admin console | First version: new sign-ups, verification queue, reset queue, platform health, terms tracker, activity log. Counts and status only. |
| 28 | 9 | IT admin page | Next dashboard after onboarding. View only on scores. |
| 29 | 9 | Landing page and privacy page | The privacy page must cover subject lists and uploads. |
| 30 | 9 | Design work | Sign-in and register design, the logo in the mock-ups, and the result sheet design. Styling comes last. |
| 31 | 9 | Offline version 1 | Encrypted on-device database, score conflict handling. |
| 32 | 9 | Paystack | Payments, after schools have tested. |
| 33 | 9 | Lawyer review of the terms | Required before real schools use them. |

## Prompt

Paste this into a new chat on the other account. Attach this document first.

```text
We are continuing the build of School Results, a Flutter app on Supabase for Nigerian schools (CornerStreams).

Read the attached handover document first. It holds the PRD, TRD, UI, specification, completed builds, details and incomplete builds.

Working rules:
- Build in the order of the incomplete builds table. Finish one item before starting the next.
- You make the code changes, run the checks you can, commit, and push to GitHub (repo Creative-Toyin/school-results, branch main).
- The user tests the app on a Windows PC (Chrome) and a Redmi 13C. After each build, give the user the test steps one at a time, in plain words, with the expected result. Wait for the result before the next step.
- Never write passwords, login codes or service role keys into the repo or the chat.
- Keep the school isolation rule: a school sees only its own data.

Start with item 1 in the incomplete builds table (multi-role tests A to C). Ask the user for the result of Test A first.
```

## File map

Paths are inside the repo’s lib folder unless stated. Read this table to find where a screen or a rule lives.

| File | What it does |
|---|---|
| main.dart | Starts Supabase and the app. Sets the theme and the localization delegates. |
| auth/auth_service.dart | Teacher email and sign-in, and the check for an unfinished setup. |
| screens/welcome_screen.dart, landing_screen.dart | First screens a visitor sees. |
| screens/sign_in_screen.dart | Admin and teacher sign-in. Sends admins and principals to the admin page. |
| corner_sign_in_screen.dart, corner_console_screen.dart, corner_console_service.dart | CornerStreams support sign-in and console. Console is counts and status only. |
| screens/onboarding_screen.dart | Registration steps for a new school. |
| screens/finish_setup_screen.dart | Six required steps and the terms tick. Sets setup as finished. |
| screens/home_screen.dart | Admin home: setup checklist, reports, terms, setup templates. Needs the per-class fix. |
| screens/admin_dashboard_screen.dart | Admin dashboard tiles and drawer. |
| widgets/setup_status_banner.dart | Per-class and per-subject setup checks shown on the admin dashboard. |
| screens/setup_templates_screen.dart, setup_read_first.dart | Setup templates page, with the read-first text and tick. |
| screens/classes_screen.dart | Classes. |
| screens/subjects_screen.dart, suggested_subjects_screen.dart | Subjects per class, and suggested NERDC subjects. |
| screens/students_screen.dart | Students. |
| screens/assignments_screen.dart | Teacher assignments per class and subject. |
| screens/grade_bands_screen.dart | Grade bands per level. |
| screens/school_profile_screen.dart | School profile section in Settings. |
| screens/comment_bank_screen.dart | Comment bank upload per report type. |
| screens/staff_screen.dart | Add one teacher, add many from Excel, roles switch, Change roles, Reset code, staff list. |
| screens/xlsx_dropdown.dart | Adds the Role dropdown to an Excel file by editing its XML. |
| data/subject_template.dart, data/nerdc_subjects.dart | Subject template reading and the NERDC subject list. |
| teacher_score_screen.dart, teacher_score_service.dart | Teacher subject screen, score sheet download and upload. |
| teacher_report_screen.dart, teacher_report_service.dart | Teacher report, submit for vetting. |
| teacher_excel_screen.dart | Teacher Excel score sheet. |
| vetting_screen.dart, vetting_service.dart | SME vetting and flags. |
| principal_review_screen.dart, principal_review_service.dart | Principal review, approval and sending back. |
| results_screen.dart | Results tab for admins, with one open report at a time. |
| results_charts_screen.dart | Charts page: subject averages and score spread. |
| screens/class_summary_screen.dart, broadsheet_screen.dart | Class summary and broadsheets. |
| screens/student_detail_screen.dart, student_summary_screen.dart | Student detail table and student summary. |
| screens/audit_log_screen.dart | Audit log, read only. |
| admin_term_screen.dart, admin_term_service.dart | Terms and reports: active term, full-term switch. |
| scoring/grade.dart, subject_score.dart, term_result.dart | Grade and score calculations. |
| theme/app_theme.dart, logo_colours.dart, school_colours.dart | Colours, the CornerStreams logo widget, and school colours. |
| widgets/press_effects.dart, fade_slide_in.dart, sign_out_button.dart | Button press effect, fade and slide on entry, sign-out button. |

**supabase folder**

- functions/create-staff-batch/index.ts: the batch staff Edge Function (deployed with Verify JWT off).
- schema.sql: out of date. Do not use it as the truth.
- policies.sql and logo_rules.sql: row-level security and logo storage rules.

**No****w in the repo**

- The current database tables, functions and the stage 1 migration. They live in the Supabase SQL editor. Exported to supabase/ on 2027-01-01.
- The create-staff Edge Function is at supabase/functions/create-staff/index.ts.

## Database exports

Exported from Supabase on 2027-01-01 and saved in the repo’s supabase folder.

| File | What it holds |
|---|---|
| Supabase Snippet Untitled query.csv | 48 database functions with their full definitions (public schema). |
| Supabase Snippet Untitled query (1).csv | Table and column list (public schema). **Part 1 of 2. Part 2 is the next file. Together they list all 23 tables**. |

**Tables ****(23 in total)****:** audit_log, classes, comment_bank, comments, corner_admins, corner_audit_log, corner_receipts, corner_school_status, grade_bands, password_reset_requests, report_flags, report_gates, school_members, school_members_backup, school_terms, schools, scores, scores_old, students, subjects, subject_assignments, teacher_reports, verification_requests.

**Export complete. No further export step is needed for tables**.

**Functions in the export:** admin and corner helpers, apply_* list uploads, get_score_sheet, has_role, is_member, principal and vetting functions, raise and resolve flags, save_score, set_staff_roles, admin_set_multiple_roles, submit_teacher_report, teacher_home, teacher_report_view and upload_scores.
