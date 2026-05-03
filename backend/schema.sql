-- Ensure guest_login has the necessary columns for chat presence (optional but recommended)
-- ALTER TABLE guest_login ADD COLUMN IF NOT EXISTS is_online BOOLEAN DEFAULT false;
-- ALTER TABLE guest_login ADD COLUMN IF NOT EXISTS last_seen TIMESTAMPTZ DEFAULT now();

-- Conversations Table (Direct or Group)
CREATE TABLE IF NOT EXISTS conversations (
    id SERIAL PRIMARY KEY,
    is_group BOOLEAN DEFAULT false,
    title VARCHAR(255),
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Conversation Members Table
-- Links existing guest_login users to conversations
CREATE TABLE IF NOT EXISTS conversation_members (
    conversation_id INTEGER REFERENCES conversations(id) ON DELETE CASCADE,
    user_id VARCHAR(255), -- Matching the data type of guest_login.loginid
    joined_at TIMESTAMPTZ DEFAULT now(),
    PRIMARY KEY (conversation_id, user_id)
);

-- Messages Table
CREATE TABLE IF NOT EXISTS messages (
    id SERIAL PRIMARY KEY,
    conversation_id INTEGER REFERENCES conversations(id) ON DELETE CASCADE,
    sender_id VARCHAR(255), -- Matching loginid
    content TEXT NOT NULL,
    message_type VARCHAR(50) DEFAULT 'text',
    media_url TEXT,
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Index for fast message retrieval
CREATE INDEX IF NOT EXISTS idx_messages_conversation_id ON messages(conversation_id);
CREATE INDEX IF NOT EXISTS idx_messages_created_at ON messages(created_at DESC);
