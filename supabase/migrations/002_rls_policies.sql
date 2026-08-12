-- Allow authenticated users to insert their own profile
create policy "Users can insert their own profile"
on users for insert
with check (auth.uid() = id);

-- Allow authenticated users to update their own profile
create policy "Users can update their own profile"
on users for update
using (auth.uid() = id);

-- Allow authenticated users to select their own profile
create policy "Users can view their own profile"
on users for select
using (auth.uid() = id);

alter table patients enable row level security;

create policy "Patients can insert their own row"
on patients for insert
with check (auth.uid() = id);

create policy "Patients can update their own row"
on patients for update
using (auth.uid() = id);

create policy "Patients can view their own row"
on patients for select
using (auth.uid() = id);

create policy "Patients can view public patient profiles"
on patients for select
using (auth.role() = 'authenticated');

CREATE POLICY "Users manage own sessions"
ON chat_sessions FOR ALL USING (auth.uid() = patient_id);

CREATE POLICY "Users manage own messages"
ON chat_messages FOR ALL USING (
  session_id IN (
    SELECT id FROM chat_sessions WHERE patient_id = auth.uid()
  )
);

-- Allow authenticated users to upload to chat-images
CREATE POLICY "Users can upload chat images"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (bucket_id = 'chat-images');

-- Allow public to view chat images
CREATE POLICY "Public can view chat images"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'chat-images');

-- Allow users to delete their own images
CREATE POLICY "Users can delete own chat images"
ON storage.objects FOR DELETE
TO authenticated
USING (bucket_id = 'chat-images' AND auth.uid()::text = (storage.foldername(name))[1]);

-- Posts policies
CREATE POLICY "Anyone can view posts" ON posts FOR SELECT USING (true);
CREATE POLICY "Patients can insert posts" ON posts FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients can soft delete own posts" ON posts FOR UPDATE USING (auth.uid() = patient_id OR EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin'));

-- Comments policies
CREATE POLICY "Anyone can view comments" ON comments FOR SELECT USING (true);
CREATE POLICY "Patients can insert comments" ON comments FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients can soft delete own comments" ON comments FOR UPDATE USING (auth.uid() = patient_id OR EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin'));

-- Likes policies
CREATE POLICY "Anyone can view post likes" ON post_likes FOR SELECT USING (true);
CREATE POLICY "Patients manage own post likes" ON post_likes FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients delete own post likes" ON post_likes FOR DELETE USING (auth.uid() = patient_id);

CREATE POLICY "Anyone can view comment likes" ON comment_likes FOR SELECT USING (true);
CREATE POLICY "Patients manage own comment likes" ON comment_likes FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients delete own comment likes" ON comment_likes FOR DELETE USING (auth.uid() = patient_id);

-- Saved posts policies
CREATE POLICY "Patients view own saved" ON saved_posts FOR SELECT USING (auth.uid() = patient_id);
CREATE POLICY "Patients save posts" ON saved_posts FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients unsave posts" ON saved_posts FOR DELETE USING (auth.uid() = patient_id);

-- Hidden posts/comments policies
CREATE POLICY "Patients view own hidden posts" ON hidden_posts FOR SELECT USING (auth.uid() = patient_id);
CREATE POLICY "Patients hide posts" ON hidden_posts FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients unhide own posts" ON hidden_posts FOR DELETE USING (auth.uid() = patient_id);

CREATE POLICY "Patients view own hidden comments" ON hidden_comments FOR SELECT USING (auth.uid() = patient_id);
CREATE POLICY "Patients hide comments" ON hidden_comments FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients unhide own comments" ON hidden_comments FOR DELETE USING (auth.uid() = patient_id);

-- Follow policies
CREATE POLICY "Authenticated users can view follows" ON patient_follows FOR SELECT TO authenticated USING (true);
CREATE POLICY "Patients can follow others" ON patient_follows FOR INSERT WITH CHECK (auth.uid() = follower_id AND follower_id <> following_id);
CREATE POLICY "Patients can unfollow others" ON patient_follows FOR DELETE USING (auth.uid() = follower_id);

-- Reports
DROP POLICY IF EXISTS "Patients can report" ON reports;
CREATE POLICY "Patients can report" ON reports
FOR INSERT
WITH CHECK (
  auth.uid() = reporter_id
  AND (
    (
      post_id IS NOT NULL
      AND EXISTS (
        SELECT 1
        FROM posts
        WHERE posts.id = reports.post_id
          AND posts.patient_id <> auth.uid()
      )
    )
    OR (
      comment_id IS NOT NULL
      AND EXISTS (
        SELECT 1
        FROM comments
        WHERE comments.id = reports.comment_id
          AND comments.patient_id <> auth.uid()
      )
    )
  )
);
CREATE POLICY "Admins view reports" ON reports FOR SELECT USING (EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin'));
CREATE POLICY "Admins update reports" ON reports FOR UPDATE USING (EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin'));

-- Activities
CREATE POLICY "Anyone can view activities" ON activities FOR SELECT USING (true);
CREATE POLICY "Admins manage activities" ON activities FOR ALL USING (EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin'));

-- Registrations
CREATE POLICY "Patients view own registrations" ON activity_registrations FOR SELECT USING (auth.uid() = patient_id);
CREATE POLICY "Patients register" ON activity_registrations FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients cancel registration" ON activity_registrations FOR UPDATE USING (auth.uid() = patient_id);

-- Sponsorships
CREATE POLICY "Anyone can view sponsorships" ON sponsorships FOR SELECT USING (true);
CREATE POLICY "Admins manage sponsorships" ON sponsorships FOR ALL USING (EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin'));

-- Sponsorship products
CREATE POLICY "Anyone can view products" ON sponsorship_products FOR SELECT USING (true);
CREATE POLICY "Admins manage products" ON sponsorship_products FOR ALL USING (EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin'));

-- Logs
CREATE POLICY "Patients insert own logs" ON user_activity_logs FOR INSERT WITH CHECK (auth.uid() = patient_id);
CREATE POLICY "Patients view own logs" ON user_activity_logs FOR SELECT USING (auth.uid() = patient_id);
CREATE POLICY "Admins view logs" ON user_activity_logs FOR SELECT USING (EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin'));

-- Storage bucket for post images
INSERT INTO storage.buckets (id, name, public) VALUES ('post-images', 'post-images', true);
CREATE POLICY "Patients upload post images" ON storage.objects FOR INSERT TO authenticated WITH CHECK (bucket_id = 'post-images');
CREATE POLICY "Public view post images" ON storage.objects FOR SELECT TO public USING (bucket_id = 'post-images');

-- Storage bucket for avatars
INSERT INTO storage.buckets (id, name, public) 
VALUES ('avatars', 'avatars', true);

CREATE POLICY "Users upload own avatar" ON storage.objects 
FOR INSERT TO authenticated 
WITH CHECK (bucket_id = 'avatars');

CREATE POLICY "Public view avatars" ON storage.objects 
FOR SELECT TO public 
USING (bucket_id = 'avatars');

CREATE POLICY "Users update own avatar" ON storage.objects
FOR UPDATE TO authenticated
USING (bucket_id = 'avatars');
