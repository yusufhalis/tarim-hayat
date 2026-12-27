-- ════════════════════════════════════════════════════════════════════════════
--  TarımHayat · 106 — Yardım metni
--
--  "Nasıl ilan verebilirim?" yanıtı telefon uygulamasında da okunur; orada sol menü yoktur.
--  Yanıtı yönetici sonradan değiştirdiyse onun metnine dokunulmaz.
-- ════════════════════════════════════════════════════════════════════════════
update public.faqs
set answer = replace(answer, 'Sol menüdeki "İlan Ver" düğmesine bas.', '"İlan Ver" düğmesine bas.')
where id = '15000000-0000-4000-8000-000000000001';
