-- Adds the OnSource Basic Email template (2026-12-08).
-- Marketo program 1352 "ONSource Basic Email" (UI: PG1352A1), already in
-- folder 654 "Automated Email Creation", which is also where clones land.
-- Run once in the Supabase SQL Editor. Safe to re-run: it inserts the row if
-- missing and refreshes the description either way.
--
-- Tokenization verified against Marketo 2026-12-08 (14 My Tokens, all `text`,
-- every one of them actually referenced by email 1158):
--   Envelope : from name -> From Name, from address -> From Address,
--              reply address -> Reply-To, subject line -> Subject
--   Body     : Eyebrow, Headline, Intro Copy, Stat One, Stat One Desc,
--              Stat Two, Stat Two Desc, Main Copy (closing copy),
--              CTA (button label), CTA Link (button href)
-- Nothing is orphaned and nothing in the email is left hardcoded except the
-- hero image, the OnSource header/footer and the standard legal block.
--
-- The form is generated from whatever the program carries, so adding or
-- retyping a token in Marketo changes the form with no code change here.

insert into eb_templates (name, description, marketo_program_id, dest_folder_id, sort)
select 'OnSource Basic Email',
       'OnSource-branded modular email. Fills the whole send: from/reply, subject, eyebrow, headline, intro, two stat cards, body copy and the CTA button.',
       1352, 654, 3
where not exists (select 1 from eb_templates where marketo_program_id = 1352);

update eb_templates
   set name        = 'OnSource Basic Email',
       description = 'OnSource-branded modular email. Fills the whole send: from/reply, subject, eyebrow, headline, intro, two stat cards, body copy and the CTA button.',
       active      = true
 where marketo_program_id = 1352;
