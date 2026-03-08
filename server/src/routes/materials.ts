import { Router, Request, Response } from 'express';
import { z } from 'zod';
import { ApiResponse, Material } from '../../../shared/types/index';

// Nested router (mergeParams for :id from parent)
const nestedRouter = Router({ mergeParams: true });

// Standalone router for /api/materials/:id
const router = Router();

const CreateMaterialSchema = z.object({
  name: z.string().min(1),
  reference: z.string().min(1),
  quantity: z.number().nonnegative(),
  unit: z.string().min(1),
  installed: z.number().nonnegative().optional().default(0),
  minStock: z.number().nonnegative().optional().default(0),
});

const UpdateMaterialSchema = z.object({
  installed: z.number().nonnegative(),
});

// GET /api/projects/:id/materials — listar materiales del proyecto
nestedRouter.get('/', async (req: Request, res: Response) => {
  const db = req.supabaseClient!;
  const { id: projectId } = req.params;

  const { data, error } = await db
    .from('materials')
    .select('*')
    .eq('project_id', projectId)
    .order('name', { ascending: true });

  if (error) {
    const response: ApiResponse<never> = { success: false, error: error.message };
    res.status(500).json(response);
    return;
  }

  const response: ApiResponse<Material[]> = { success: true, data: data ?? [] };
  res.json(response);
});

// POST /api/projects/:id/materials — añadir material al proyecto
nestedRouter.post('/', async (req: Request, res: Response) => {
  const parsed = CreateMaterialSchema.safeParse(req.body);
  if (!parsed.success) {
    const response: ApiResponse<never> = {
      success: false,
      error: parsed.error.issues.map((i) => i.message).join(', '),
    };
    res.status(400).json(response);
    return;
  }

  const db = req.supabaseClient!;
  const { id: projectId } = req.params;

  const { data, error } = await db
    .from('materials')
    .insert({ ...parsed.data, project_id: projectId })
    .select()
    .single();

  if (error) {
    const response: ApiResponse<never> = { success: false, error: error.message };
    res.status(500).json(response);
    return;
  }

  const response: ApiResponse<Material> = {
    success: true,
    data,
    message: 'Material añadido correctamente',
  };
  res.status(201).json(response);
});

// PATCH /api/materials/:id — actualizar cantidad instalada
router.patch('/:id', async (req: Request, res: Response) => {
  const parsed = UpdateMaterialSchema.safeParse(req.body);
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
    .from('materials')
    .update({ installed: parsed.data.installed })
    .eq('id', req.params.id)
    .select()
    .single();

  if (error || !data) {
    const response: ApiResponse<never> = {
      success: false,
      error: error?.message ?? 'Material no encontrado',
    };
    res.status(error ? 500 : 404).json(response);
    return;
  }

  const response: ApiResponse<Material> = {
    success: true,
    data,
    message: 'Material actualizado correctamente',
  };
  res.json(response);
});

export { nestedRouter as materialsNestedRouter, router as materialsRouter };
