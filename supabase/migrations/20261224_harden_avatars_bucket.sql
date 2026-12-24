-- Enforce server-side 2 MiB size cap and raster-only MIME allowlist on the
-- `avatars` Storage bucket so direct REST uploads cannot store SVGs, scripts,
-- HTML, or oversized payloads.
update storage.buckets
set
  file_size_limit = 2097152, -- 2 MiB
  allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp']
where id = 'avatars';
