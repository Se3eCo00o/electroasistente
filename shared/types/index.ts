// shared/types/index.ts
// Contrato entre backend y frontend — NO modificar interfaces sin consenso

export interface Project {
  id: string;
  name: string;
  client: string;
  address: string;
  installationType: 'industrial' | 'commercial' | 'residential';
  contractedPower: number; // kW
  status: 'active' | 'completed' | 'paused';
  createdAt: Date;
  updatedAt: Date;
}

export interface CableCalculation {
  id: string;
  projectId: string;
  description: string;
  power: number;         // W
  voltage: number;       // V (230 monofásico / 400 trifásico)
  length: number;        // metros
  material: 'Cu' | 'Al';
  installationType: string; // según ITC-BT-19
  result: {
    section: number;           // mm²
    maxCurrent: number;        // A
    voltageDrop: number;       // %
    itcReference: string;      // ej: 'ITC-BT-19, Tabla 1'
    suggestedBreaker: number;  // A
    isValid: boolean;
  };
  requiresHumanValidation: boolean;
  createdAt: Date;
}

export interface Material {
  id: string;
  projectId: string;
  name: string;
  reference: string;   // referencia comercial
  quantity: number;
  unit: string;        // m, ud, kg...
  installed: number;
  pending: number;
  minStock: number;    // alerta si pending < minStock
}

export interface DailyLog {
  id: string;
  projectId: string;
  date: Date;
  summary: string;
  activities: string[];
  materialsUsed: { materialId: string; quantity: number }[];
  photos: string[];    // URLs de Supabase Storage
  createdBy: string;   // userId
}

export interface ApiResponse<T> {
  success: boolean;
  data?: T;
  error?: string;
  message?: string;
}
