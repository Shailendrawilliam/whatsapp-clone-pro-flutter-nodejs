const express = require('express');
const http = require('http');
const { Server } = require('socket.io');
const { Pool } = require('pg');
const jwt = require('jsonwebtoken');
const cors = require('cors');
require('dotenv').config();

const app = express();
const server = http.createServer(app);
const io = new Server(server, {
    cors: { origin: "*", methods: ["GET", "POST"] }
});

app.use(cors());
app.use(express.json());

const pool = new Pool({
    user: process.env.DB_USERNAME || 'postgres',
    host: process.env.DB_HOST || 'localhost',
    database: process.env.DB_DATABASE || 'upic06nov',
    password: process.env.DB_PASSWORD || '123456',
    port: process.env.DB_PORT || 5432,
});

console.log('Attempting to connect to DB:', {
    user: process.env.DB_USERNAME || 'postgres',
    database: process.env.DB_DATABASE || 'upic06nov'
});

// Test DB Connection
pool.connect((err, client, release) => {
    if (err) {
        return console.error('Error acquiring client', err.stack);
    }
    console.log('Successfully connected to PostgreSQL');
    release();
});

// --- AUTH ROUTES ---
app.post('/api/auth/login', async (req, res) => {
    const { loginid, password } = req.body;
    try {
        const result = await pool.query('SELECT * FROM guest_login WHERE loginid = $1 AND password = $2 AND can_chat = 1', [loginid, password]);
        if (result.rows.length === 0) return res.status(401).json({ error: "Invalid Login ID or Password" });

        const user = result.rows[0];
        const token = jwt.sign({ id: user.loginid }, process.env.JWT_SECRET);
        res.json({ 
            user: { id: user.loginid, mobile: user.mobile, state: user.state_code, gender: user.gender }, 
            token 
        });
    } catch (err) {
        res.status(500).json({ error: "Login failed" });
    }
});

// --- CHAT ROUTES ---
app.post('/api/chats/group', async (req, res) => {
    const { title, userIds } = req.body;
    try {
        const uniqueUserIds = [...new Set(userIds)];
        const convResult = await pool.query('INSERT INTO conversations (is_group, title) VALUES (true, $1) RETURNING id', [title]);
        const chatId = convResult.rows[0].id;
        for (const uid of uniqueUserIds) {
            await pool.query('INSERT INTO conversation_members (conversation_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING', [chatId, uid]);
        }
        res.json({ id: chatId, title });
    } catch (err) {
        res.status(500).json({ error: "Failed to create group" });
    }
});

app.get('/api/chats', async (req, res) => {
    const userId = req.query.userId;
    try {
        const result = await pool.query(
            `SELECT c.*, 
            (SELECT content FROM messages WHERE conversation_id = c.id ORDER BY created_at DESC LIMIT 1) as last_message,
            (SELECT created_at FROM messages WHERE conversation_id = c.id ORDER BY created_at DESC LIMIT 1) as last_message_time,
            (SELECT json_agg(user_id) FROM conversation_members WHERE conversation_id = c.id) as participants
            FROM conversations c
            JOIN conversation_members cm ON c.id = cm.conversation_id
            WHERE cm.user_id = $1`,
            [userId]
        );

        const mergedChats = new Map();
        for (const chat of result.rows) {
            if (chat.is_group) {
                mergedChats.set(`group_${chat.id}`, chat);
            } else {
                const participants = chat.participants || [];
                const otherUser = participants.find(id => id !== userId) || userId;
                const existing = mergedChats.get(otherUser);
                if (!existing || (new Date(chat.last_message_time) > new Date(existing.last_message_time))) {
                    mergedChats.set(otherUser, chat);
                }
            }
        }
        const finalChats = Array.from(mergedChats.values()).sort((a, b) => new Date(b.last_message_time || 0) - new Date(a.last_message_time || 0));
        res.json(finalChats);
    } catch (err) {
        res.status(500).json({ error: "Failed to fetch chats" });
    }
});

app.get('/api/chats/:chatId/messages', async (req, res) => {
    const { chatId } = req.params;
    try {
        const chatInfo = await pool.query('SELECT is_group FROM conversations WHERE id = $1', [chatId]);
        if (chatInfo.rows.length === 0) return res.json([]);

        let query;
        let params = [chatId];
        if (chatInfo.rows[0].is_group) {
            query = 'SELECT * FROM messages WHERE conversation_id = $1 ORDER BY created_at DESC';
        } else {
            query = `WITH participants AS (SELECT user_id FROM conversation_members WHERE conversation_id = $1)
                     SELECT m.* FROM messages m JOIN conversations c ON m.conversation_id = c.id
                     WHERE c.is_group = false AND m.conversation_id IN (
                         SELECT conversation_id FROM conversation_members 
                         WHERE user_id IN (SELECT user_id FROM participants)
                         GROUP BY conversation_id HAVING COUNT(DISTINCT user_id) = 2
                     ) ORDER BY m.created_at DESC`;
        }
        const result = await pool.query(query, params);
        res.json(result.rows);
    } catch (err) {
        res.status(500).json({ error: "Failed to fetch messages" });
    }
});

app.get('/api/users', async (req, res) => {
    const { search, offset = 0, limit = 20 } = req.query;
    try {
        let query = 'SELECT loginid, mobile, state_code, gender, is_online, last_seen FROM guest_login WHERE can_chat = 1';
        let params = [];
        if (search) {
            query += ' AND (loginid ILIKE $1 OR mobile ILIKE $1)';
            params.push(`%${search}%`);
            query += ' LIMIT $2 OFFSET $3';
            params.push(limit, offset);
        } else {
            query += ' LIMIT $1 OFFSET $2';
            params.push(limit, offset);
        }
        const result = await pool.query(query, params);
        res.json(result.rows);
    } catch (err) {
        res.status(500).json({ error: "Failed to fetch users" });
    }
});

// --- SOCKET.IO LOGIC ---
const activeUsers = new Map(); // userId -> socketId

io.on('connection', (socket) => {
    socket.on('join', async (userId) => {
        activeUsers.set(userId, socket.id);
        await pool.query('UPDATE guest_login SET is_online = true WHERE loginid = $1', [userId]);
        io.emit('user_status', { userId, isOnline: true });
        console.log(`User ${userId} online`);
    });

    socket.on('sendMessage', async (data) => {
        const { receiverId, senderId, text, chatId } = data;
        try {
            let finalChatId;
            if (chatId === 'new') {
                const existingConv = await pool.query(
                    `SELECT conversation_id FROM conversation_members WHERE user_id IN ($1, $2) 
                     AND conversation_id IN (SELECT id FROM conversations WHERE is_group = false)
                     GROUP BY conversation_id HAVING COUNT(DISTINCT user_id) = 2`, [senderId, receiverId]);
                if (existingConv.rows.length > 0) {
                    finalChatId = existingConv.rows[0].conversation_id;
                } else {
                    const convResult = await pool.query('INSERT INTO conversations (is_group) VALUES (false) RETURNING id');
                    finalChatId = convResult.rows[0].id;
                    await pool.query('INSERT INTO conversation_members (conversation_id, user_id) VALUES ($1, $2), ($1, $3)', [finalChatId, senderId, receiverId]);
                }
            } else {
                finalChatId = parseInt(chatId);
            }

            const msgResult = await pool.query(
                'INSERT INTO messages (conversation_id, sender_id, content, status) VALUES ($1, $2, $3, 0) RETURNING *',
                [finalChatId, senderId, text]
            );
            const newMessage = msgResult.rows[0];

            const receiverSocketId = activeUsers.get(receiverId);
            if (receiverSocketId) {
                // If receiver is online, mark as delivered (status 1)
                await pool.query('UPDATE messages SET status = 1 WHERE id = $1', [newMessage.id]);
                newMessage.status = 1;
                io.to(receiverSocketId).emit('message', newMessage);
            }
            
            socket.emit('message', newMessage);
            // Also notify both users to update their chat lists
            io.to(receiverSocketId).emit('update_chat_list');
            socket.emit('update_chat_list');

        } catch (err) {
            console.error('Socket Error:', err);
        }
    });

    socket.on('typing', (data) => {
        const { recipientId, senderId, isTyping } = data;
        const recipientSocketId = activeUsers.get(recipientId);
        if (recipientSocketId) io.to(recipientSocketId).emit('typing', { senderId, isTyping });
    });

    socket.on('disconnect', async () => {
        for (let [userId, socketId] of activeUsers.entries()) {
            if (socketId === socket.id) {
                activeUsers.delete(userId);
                await pool.query('UPDATE guest_login SET is_online = false, last_seen = NOW() WHERE loginid = $1', [userId]);
                io.emit('user_status', { userId, isOnline: false, lastSeen: new Date() });
                console.log(`User ${userId} offline`);
                break;
            }
        }
    });
});

const PORT = process.env.PORT || 5005;
server.listen(PORT, () => console.log(`Server running on port ${PORT}`));
