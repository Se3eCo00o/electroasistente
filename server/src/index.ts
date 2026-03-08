import 'dotenv/config';
import express from 'express';
import cors from 'cors';

import healthRouter from './routes/health';
import projectsRouter from './routes/projects';
import calculationsRouter from './routes/calculations';
import calculationsStandaloneRouter from './routes/calculations-standalone';
import { materialsNestedRouter, materialsRouter } from './routes/materials';
import { authenticate } from './middleware/auth';
import { errorHandler } from './middleware/error-handler';
import { notFound } from './middleware/not-found';

const app = express();
const PORT = Number(process.env.PORT) || 3001;

// ── Middleware ────────────────────────────────────────────────────────────────

app.use(
  cors({
    origin: process.env.CORS_ORIGIN ?? 'http://localhost:5173', // Vite dev server
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
    allowedHeaders: ['Content-Type', 'Authorization'],
    credentials: true,
  }),
);

app.use(express.json({ limit: '1mb' }));
app.use(express.urlencoded({ extended: true }));

// ── Public routes ─────────────────────────────────────────────────────────────

app.use('/api/health', healthRouter);

// ── Protected routes (JWT required) ──────────────────────────────────────────

app.use('/api/projects', authenticate, projectsRouter);
app.use('/api/projects/:id/calculations', authenticate, calculationsRouter);
app.use('/api/calculations', authenticate, calculationsStandaloneRouter);
app.use('/api/projects/:id/materials', authenticate, materialsNestedRouter);
app.use('/api/materials', authenticate, materialsRouter);

// ── Error handling (must be last) ────────────────────────────────────────────

app.use(notFound);
app.use(errorHandler);

// ── Start ─────────────────────────────────────────────────────────────────────

app.listen(PORT, () => {
  console.log(`[server] ElectroAsistente API running on http://localhost:${PORT}`);
});

export default app;
