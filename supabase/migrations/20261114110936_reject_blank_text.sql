-- Fix from the feed review: btrim() strips only spaces, so text made only of newlines or tabs passed the
-- "not blank" checks and showed as an empty post, comment or name. Require one character that is not white space.

alter table public.posts
  drop constraint posts_body_check,
  add constraint posts_body_check check (body is null or (char_length(body) between 1 and 2000 and body ~ '[^[:space:]]'));

alter table public.post_comments
  drop constraint post_comments_body_check,
  add constraint post_comments_body_check check (char_length(body) between 1 and 1000 and body ~ '[^[:space:]]');

alter table public.profiles
  drop constraint profiles_full_name_check,
  add constraint profiles_full_name_check check (char_length(full_name) between 1 and 80 and full_name ~ '[^[:space:]]'),
  drop constraint profiles_company_name_check,
  add constraint profiles_company_name_check check (char_length(company_name) between 1 and 120 and company_name ~ '[^[:space:]]'),
  drop constraint profiles_education_check,
  add constraint profiles_education_check check (char_length(education) between 1 and 200 and education ~ '[^[:space:]]');
