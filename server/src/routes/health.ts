import { Router, Request, Response } from 'express';
import { ApiResponse } from '../../../shared/types/index';

const router = Router();

router.get('/', (_req: Request, res: Response) => {
  const response: ApiResponse<{ status: string; timestamp: string }> = {
    success: true,
    data: {
      status: 'ok',
      timestamp: new Date().toISOString(),
    },
    message: 'ElectroAsistente API is running',
  };
  res.json(response);
});

export default router;
