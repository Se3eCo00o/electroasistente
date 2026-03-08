import { Router, Request, Response } from 'express';
import { z } from 'zod';
import { ApiResponse, CableCalculation } from '../../../shared/types/index';

const router = Router({ mergeParams: true });

const ResultSchema = z.object({
  section: z.number().nonnegative(),       // mm²
  maxCurrent: z.number().nonnegative(),    // A
  voltageDrop: z.number().nonnegative(),   // %
  itcReference: z.string().min(1),         // ej: 'ITC-BT-19, Tabla 1'
  suggestedBreaker: z.number().nonnegative(), // A
  isValid: z.boolean(),
});

const CreateCalculationSchema = z.object({
  description: z.string().min(1),
  power: z.number().positive(),       // W
  voltage: z.number().refine((v) => v === 230 || v === 400, {
    message: 'Tensión debe ser 230 V (monofásico) o 400 V (trifásico)',
  }),
  length: z.number().positive(),      // metros
  material: z.enum(['Cu', 'Al']),
  installationType: z.string().min(1), // según ITC-BT-19
  result: ResultSchema,
  requiresHumanValidation: z.boolean(),
});

// GET /api/projects/:id/calculations — listar cálculos del proyecto
router.get('/', async (req: Request, res: Response) => {
  const db = req.supabaseClient!;
  const { id: projectId } = req.params;

  const { data, error } = await db
    .from('calculations')
    .select('*')
    .eq('project_id', projectId)
    .order('created_at', { ascending: false });

  if (error) {
    const response: ApiResponse<never> = { success: false, error: error.message };
    res.status(500).json(response);
    return;
  }

  const response: ApiResponse<CableCalculation[]> = { success: true, data: data ?? [] };
  res.json(response);
});

// POST /api/projects/:id/calculations — crear cálculo
router.post('/', async (req: Request, res: Response) => {
  const parsed = CreateCalculationSchema.safeParse(req.body);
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
    .from('calculations')
    .insert({ ...parsed.data, project_id: projectId })
    .select()
    .single();

  if (error) {
    const response: ApiResponse<never> = { success: false, error: error.message };
    res.status(500).json(response);
    return;
  }

  const response: ApiResponse<CableCalculation> = {
    success: true,
    data,
    message: 'Cálculo creado correctamente',
  };
  res.status(201).json(response);
});

export default router;
