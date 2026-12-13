-- License date checks must not depend on a connection's session timezone.
alter function public.save_license(text,text,date) set timezone = 'UTC';
alter function public.review_license(uuid,text) set timezone = 'UTC';
