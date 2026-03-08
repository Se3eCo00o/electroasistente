import { Router, Request, Response } from 'express';
import { ApiResponse, CableCalculation } from '../../../shared/types/index';

const router = Router();

// GET /api/calculations/:id — obtener cálculo por ID
router.get('/:id', async (req: Request, res: Response) => {
  const db = req.supabaseClient!;

  const { data, error } = await db
    .from('calculations')
    .select('*')
    .eq('id', req.params.id)
    .single();

  if (error || !data) {
    const response: ApiResponse<never> = { success: false, error: 'Cálculo no encontrado' };
    res.status(404).json(response);
    return;
  }

  const response: ApiResponse<CableCalculation> = { success: true, data };
  res.json(response);
});

export default router;
