-- Adds the OnSource Basic Email template (2026-12-08).
-- Marketo program 1352 "ONSource Basic Email" (UI: PG1352A1), already in
-- folder 654 "Automated Email Creation", which is also where clones land.
-- Run once in the Supabase SQL Editor.
--
-- Heads-up on this program's tokenization (verified against Marketo 2026-12-08):
--   * Only TWO My Tokens exist: 'from name' and 'subject line' (both text), so
--     that is all the form can offer today. Both are correctly referenced by
--     email 1158's From Name / Subject fields.
--   * Email 1158 also references {{my.from address}} and {{my.reply address}},
--     and NEITHER token exists in the program or in folder 654 — clones will
--     have an empty from/reply address until those tokens are created.
--   * The body modules (headline, intro, stat cards, closing copy, button,
--     hero image) are plain mktoText/mktoImg regions with no tokens, so the
--     app cannot fill them; they are edited by hand in Marketo after cloning.
-- Add tokens to program 1352 and they appear in the form automatically — the
-- app reads whatever the program carries, no code change needed.

insert into eb_templates (name, description, marketo_program_id, dest_folder_id, sort)
select 'OnSource Basic Email',
       'OnSource-branded modular email. Sets the from name and subject line; the body modules are built in the Marketo editor after cloning.',
       1352, 654, 3
where not exists (select 1 from eb_templates where marketo_program_id = 1352);
