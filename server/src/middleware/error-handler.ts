import { Request, Response, NextFunction } from 'express';
import { ApiResponse } from '../../../shared/types/index';

export interface AppError extends Error {
  statusCode?: number;
}

export function errorHandler(
  err: AppError,
  _req: Request,
  res: Response,
  _next: NextFunction,
): void {
  const statusCode = err.statusCode ?? 500;
  const response: ApiResponse<never> = {
    success: false,
    error: err.message ?? 'Internal server error',
  };

  console.error(`[ERROR] ${statusCode} — ${err.message}`);
  res.status(statusCode).json(response);
}
