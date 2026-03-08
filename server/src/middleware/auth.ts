import { Request, Response, NextFunction } from 'express';
import { createClient } from '@supabase/supabase-js';
import { ApiResponse } from '../../../shared/types/index';

const SUPABASE_URL = process.env.SUPABASE_URL!;
const SUPABASE_ANON_KEY = process.env.SUPABASE_ANON_KEY!;

function extractToken(req: Request): string | null {
  const authHeader = req.headers.authorization;
  if (!authHeader?.startsWith('Bearer ')) return null;
  return authHeader.slice(7);
}

export async function authenticate(req: Request, res: Response, next: NextFunction): Promise<void> {
  const token = extractToken(req);

  if (!token) {
    const response: ApiResponse<never> = {
      success: false,
      error: 'Authorization token requerido',
    };
    res.status(401).json(response);
    return;
  }

  // Create a per-request client with the user's token so RLS applies automatically
  const userClient = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    global: {
      headers: { Authorization: `Bearer ${token}` },
    },
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  const { data, error } = await userClient.auth.getUser(token);

  if (error || !data.user) {
    const response: ApiResponse<never> = {
      success: false,
      error: 'Token inválido o expirado',
    };
    res.status(401).json(response);
    return;
  }

  req.user = data.user;
  req.supabaseClient = userClient;
  next();
}
