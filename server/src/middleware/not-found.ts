import { Request, Response } from 'express';
import { ApiResponse } from '../../../shared/types/index';

export function notFound(_req: Request, res: Response): void {
  const response: ApiResponse<never> = {
    success: false,
    error: 'Route not found',
  };
  res.status(404).json(response);
}
