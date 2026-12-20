-- Seed the existing FR and AR-TN notification templates with safe dynamic placeholders.
-- Only untouched default copy is updated; customized admin content is preserved.
with defaults(code, language_code, old_title, old_body, new_title, new_body) as (
  values
  ('waitlist_promoted','fr','Une place s''est libérée !','Tu as été promu depuis la liste d''attente. Ta participation au match est confirmée.','Une place s''est libérée pour {{match_name}} !','Salut {{player_name}}, ta place est confirmée pour {{match_name}} le {{match_date}} à {{match_time}}. Terrain : {{match_location}}.'),
  ('waitlist_promoted','ar-TN','تم تأكيد مكانك!','تمت ترقيتك من قائمة الانتظار وأصبح مكانك مؤكداً في المباراة.','تم تأكيد مكانك في {{match_name}}!','مرحبًا {{player_name}}، تم تأكيد مكانك في {{match_name}} يوم {{match_date}} على الساعة {{match_time}}. الملعب: {{match_location}}.'),
  ('match_cancelled','fr','Match annulé','Le match auquel tu étais inscrit a été annulé par l''organisateur.','Match annulé : {{match_name}}','Salut {{player_name}}, le match {{match_name}} prévu le {{match_date}} à {{match_time}} a été annulé.'),
  ('match_cancelled','ar-TN','تم إلغاء المباراة','تم إلغاء المباراة التي سجلت فيها من قبل المنظم.','تم إلغاء المباراة: {{match_name}}','مرحبًا {{player_name}}، تم إلغاء المباراة {{match_name}} المبرمجة يوم {{match_date}} على الساعة {{match_time}}.'),
  ('match_postponed','fr','Match reporté','Ton match a été reporté. Consulte les nouvelles informations.','Match reporté : {{match_name}}','Salut {{player_name}}, le match était prévu le {{previous_match_date}} à {{previous_match_time}}. Nouveau rendez-vous : {{new_match_date}} à {{new_match_time}}.'),
  ('match_postponed','ar-TN','تم تأجيل المباراة','تم تأجيل مباراتك. يرجى الاطلاع على الموعد الجديد والتفاصيل.','تم تأجيل المباراة: {{match_name}}','مرحبًا {{player_name}}، كانت المباراة مبرمجة يوم {{previous_match_date}} على الساعة {{previous_match_time}}. الموعد الجديد: {{new_match_date}} على الساعة {{new_match_time}}.'),
  ('match_reminder','fr','Ton match approche !','N’oublie pas ton match prévu dans une heure. Ouvre l’application pour consulter les détails.','Ton match approche : {{match_name}}','Salut {{player_name}}, rendez-vous le {{match_date}} à {{match_time}} à {{match_location}}.'),
  ('match_reminder','ar-TN','مباراتك تقترب!','تذكير: مباراتك بعد ساعة واحدة. افتح التطبيق للاطلاع على التفاصيل.','مباراتك تقترب: {{match_name}}','مرحبًا {{player_name}}، موعدك يوم {{match_date}} على الساعة {{match_time}} في {{match_location}}.'),
  ('match_updated','fr','Match modifié','Les informations de ton match ont été modifiées. Consulte les nouveaux détails.','Match modifié : {{match_name}}','Salut {{player_name}}, les informations de {{match_name}} ont changé. Avant : {{previous_match_date}} à {{previous_match_time}}. Maintenant : {{new_match_date}} à {{new_match_time}}.'),
  ('match_updated','ar-TN','تم تعديل المباراة','تم تغيير معلومات المباراة. يرجى الاطلاع على التفاصيل الجديدة.','تم تعديل المباراة: {{match_name}}','مرحبًا {{player_name}}، تم تغيير معلومات {{match_name}}. الموعد السابق: {{previous_match_date}} على الساعة {{previous_match_time}}. الموعد الجديد: {{new_match_date}} على الساعة {{new_match_time}}.'),
  ('attendance_present','fr','Présence enregistrée','Ta présence au match a été enregistrée.','Présence enregistrée : {{match_name}}','Salut {{player_name}}, ta présence au match {{match_name}} du {{match_date}} a été enregistrée.'),
  ('attendance_present','ar-TN','تم تسجيل حضورك','تم تأكيد حضورك في المباراة.','تم تسجيل حضورك: {{match_name}}','مرحبًا {{player_name}}، تم تسجيل حضورك في مباراة {{match_name}} يوم {{match_date}}.'),
  ('attendance_absent','fr','Absence enregistrée','Ton absence au match a été enregistrée.','Absence enregistrée : {{match_name}}','Salut {{player_name}}, ton absence au match {{match_name}} du {{match_date}} a été enregistrée.'),
  ('attendance_absent','ar-TN','تم تسجيل غيابك','تم تسجيل غيابك عن المباراة.','تم تسجيل غيابك: {{match_name}}','مرحبًا {{player_name}}، تم تسجيل غيابك عن مباراة {{match_name}} يوم {{match_date}}.'),
  ('reliability_unlocked','fr','Ton score est disponible !','Tu as atteint le nombre de matchs nécessaires pour débloquer ton score de fiabilité.','Ton score de fiabilité est disponible !','Salut {{player_name}}, ton score est de {{reliability_score}} après {{evaluated_matches_count}} matchs évalués : {{present_matches_count}} présences et {{absent_matches_count}} absences.'),
  ('reliability_unlocked','ar-TN','أصبحت نسبة موثوقيتك متاحة!','لقد أكملت العدد المطلوب من المباريات وأصبحت نسبة موثوقيتك متاحة.','أصبحت نسبة موثوقيتك متاحة!','مرحبًا {{player_name}}، أصبحت نسبة موثوقيتك {{reliability_score}} بعد تقييم {{evaluated_matches_count}} مباريات: {{present_matches_count}} حضور و{{absent_matches_count}} غياب.'),
  ('reliability_updated','fr','Score de fiabilité mis à jour','Ton score de fiabilité a été mis à jour après l''évaluation de tes derniers matchs.','Ton score de fiabilité a évolué','Salut {{player_name}}, ton score est maintenant de {{reliability_score}} après {{evaluated_matches_count}} matchs évalués : {{present_matches_count}} présences et {{absent_matches_count}} absences.'),
  ('reliability_updated','ar-TN','تم تحديث نسبة موثوقيتك','تم تحديث نسبة موثوقيتك بعد تقييم مبارياتك الأخيرة.','تم تحديث نسبة موثوقيتك','مرحبًا {{player_name}}، أصبحت نسبة موثوقيتك الآن {{reliability_score}} بعد تقييم {{evaluated_matches_count}} مباريات: {{present_matches_count}} حضور و{{absent_matches_count}} غياب.')
)
update public.notification_translations tr
set title = d.new_title, body = d.new_body, updated_at = now()
from defaults d
join public.notification_templates t on t.code = d.code
where tr.template_id = t.id
  and tr.language_code = d.language_code
  and tr.title = d.old_title
  and tr.body = d.old_body;