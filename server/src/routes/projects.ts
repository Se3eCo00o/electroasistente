import { Router, Request, Response } from 'express';
import { z } from 'zod';
import { ApiResponse, Project } from '../../../shared/types/index';

const router = Router();

const CreateProjectSchema = z.object({
  name: z.string().min(1),
  client: z.string().min(1),
  address: z.string().min(1),
  installationType: z.enum(['industrial', 'commercial', 'residential']),
  contractedPower: z.number().positive(),
  status: z.enum(['active', 'completed', 'paused']).optional().default('active'),
});

const UpdateProjectSchema = CreateProjectSchema.partial();

// GET /api/projects — listar proyectos del usuario autenticado
router.get('/', async (req: Request, res: Response) => {
  const db = req.supabaseClient!;

  const { data, error } = await db
    .from('projects')
    .select('*')
    .order('created_at', { ascending: false });

  if (error) {
    const response: ApiResponse<never> = { success: false, error: error.message };
    res.status(500).json(response);
    return;
  }

  const response: ApiResponse<Project[]> = { success: true, data: data ?? [] };
  res.json(response);
});

// POST /api/projects — crear proyecto
router.post('/', async (req: Request, res: Response) => {
  const parsed = CreateProjectSchema.safeParse(req.body);
  if (!parsed.success) {
    const response: ApiResponse<never> = {
      success: false,
      error: parsed.error.issues.map((i) => i.message).join(', '),
    };
    res.status(400).json(response);
    return;
  }

  const db = req.supabaseClient!;
  const { data, error } = await db
    .from('projects')
    .insert({ ...parsed.data, user_id: req.user!.id })
    .select()
    .single();

  if (error) {
    const response: ApiResponse<never> = { success: false, error: error.message };
    res.status(500).json(response);
    return;
  }

  const response: ApiResponse<Project> = {
    success: true,
    data,
    message: 'Proyecto creado correctamente',
  };
  res.status(201).json(response);
});

// GET /api/projects/:id — obtener proyecto por ID
router.get('/:id', async (req: Request, res: Response) => {
  const db = req.supabaseClient!;
  const { data, error } = await db
    .from('projects')
    .select('*')
    .eq('id', req.params.id)
    .single();

  if (error || !data) {
    const response: ApiResponse<never> = { success: false, error: 'Proyecto no encontrado' };
    res.status(404).json(response);
    return;
  }

  const response: ApiResponse<Project> = { success: true, data };
  res.json(response);
});

// PATCH /api/projects/:id — actualizar estado/datos
router.patch('/:id', async (req: Request, res: Response) => {
  const parsed = UpdateProjectSchema.safeParse(req.body);
  if (!parsed.success) {
    const response: ApiResponse<never> = {
      success: false,
      error: parsed.error.issues.map((i) => i.message).join(', '),
    };
    res.status(400).json(response);
    return;
  }

  const db = req.supabaseClient!;
  const { data, error } = await db
    .from('projects')
    .update(parsed.data)
    .eq('id', req.params.id)
    .select()
    .single();

  if (error || !data) {
    const response: ApiResponse<never> = {
      success: false,
      error: error?.message ?? 'Proyecto no encontrado',
    };
    res.status(error ? 500 : 404).json(response);
    return;
  }

  const response: ApiResponse<Project> = {
    success: true,
    data,
    message: 'Proyecto actualizado correctamente',
  };
  res.json(response);
});

// DELETE /api/projects/:id — eliminar proyecto
router.delete('/:id', async (req: Request, res: Response) => {
  const db = req.supabaseClient!;
  const { error } = await db.from('projects').delete().eq('id', req.params.id);

  if (error) {
    const response: ApiResponse<never> = { success: false, error: error.message };
    res.status(500).json(response);
    return;
  }

  const response: ApiResponse<null> = {
    success: true,
    data: null,
    message: 'Proyecto eliminado correctamente',
  };
  res.json(response);
});

export default router;
