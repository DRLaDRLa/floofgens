SELECT
  notes.id,
  notes.post_id,
  notes.creator_id,
  notes.x,
  notes.y,
  notes.width,
  notes.height,
  notes.body,
  notes.is_active,
  notes.version,
  notes.created_at,
  notes.updated_at
FROM notes
ORDER BY notes.id
