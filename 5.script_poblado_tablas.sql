-- =====================================================================
-- 5. POBLADO DE TABLAS Y PRUEBAS DE ACEPTACIÓN (IISSIFIT)
-- =====================================================================

USE iissifit;

-- 1. Usuarios (2 Admins, 2 Entrenadores, 3 Socios)
INSERT INTO Usuarios (usuarioId, dni, nombre, apellidos, email, telefono, contrasena, fechaAlta, tipoUsuario) VALUES
(1, '11111111A', 'Miguel Ángel', 'López Velasco', 'admin1@iissifit.com', '600111111', 'admin1234', '2026-01-10', 'Administrador'),
(2, '22222222B', 'Alejandro', 'Jerez Gavira', 'admin2@iissifit.com', '600222222', 'admin5678', '2026-01-15', 'Administrador'),
(3, '33333333C', 'Carlos', 'Ruiz Moreno', 'carlos.coach@iissifit.com', '600333333', 'coach1234', '2026-02-01', 'Entrenador'),
(4, '44444444D', 'Laura', 'Sánchez Gil', 'laura.coach@iissifit.com', '600444444', 'coach5678', '2026-03-01', 'Entrenador'),
(5, '55555555E', 'Juan', 'Pérez Martín', 'juan.perez@email.com', '600555555', 'socio1234', '2026-10-01', 'Socio'),
(6, '66666666F', 'María', 'Gómez Díaz', 'maria.gomez@email.com', '600666666', 'socio5678', '2026-10-15', 'Socio'),
(7, '77777777G', 'Pedro', 'Navarro Soto', 'pedro.navarro@email.com', '600777777', 'socio9012', '2026-11-01', 'Socio');

-- 2. Subtipos: Administradores y Entrenadores
INSERT INTO Administradores (usuarioId) VALUES (1), (2);

INSERT INTO Entrenadores (usuarioId, especialidad, fechaContratacion, estadoLaboral) VALUES
(3, 'Spinning y Cardio', '2026-02-01', 'activo'),
(4, 'Yoga y Pilates', '2026-03-01', 'activo');

-- 3. Membresías
INSERT INTO Membresias (membresiaId, nombre, descripcion, precio, duracionDias, serviciosIncluidos, estadoDisponibilidad) VALUES
(1, 'Mensual Básica', 'Acceso completo al gimnasio y clases dirigidas durante 30 días', 35.00, 30, 'Sala musculación + Clases grupales', 'disponible'),
(2, 'Trimestral Plus', 'Acceso completo durante 90 días con descuento', 95.00, 90, 'Sala musculación + Clases + Taquilla', 'disponible'),
(3, 'Anual Premium', 'Acceso ilimitado anual con todos los servicios', 300.00, 365, 'Todo incluido + Valoración mensual', 'disponible');

-- 4. Salas (Escenario 1: Sala 1 con aforo 20)
INSERT INTO Salas (salaId, nombre, ubicacion, aforoMaximo, tipoActividad, estadoDisponibilidad) VALUES
(1, 'Sala 1', 'Planta Baja', 20, 'Spinning', 'disponible'),
(2, 'Sala Zen', 'Primera Planta', 15, 'Yoga y Pilates', 'disponible'),
(3, 'Sala Funcional', 'Planta Baja', 25, 'Cross Training', 'disponible');

-- 5. Socios (Juan Pérez activo, María Gómez activa, Pedro inactivo)
INSERT INTO Socios (usuarioId, fechaNacimiento, direccion, estado, membresiaActualId, fechaInicioMembresia) VALUES
(5, '1998-05-12', 'Av. Reina Mercedes 12, Sevilla', 'activo', 1, '2026-12-01'),
(6, '1995-09-23', 'C/ San Jacinto 45, Sevilla', 'activo', 3, '2026-12-01'),
(7, '2001-03-08', 'C/ Asunción 18, Sevilla', 'inactivo', NULL, NULL);

-- 6. Inscripciones (vigentes para diciembre 2026 y 2027)
INSERT INTO Inscripciones (inscripcionId, socioId, membresiaId, fechaInicio, fechaFin, estado) VALUES
(1, 5, 1, '2026-12-01', '2026-12-31', 'vigente'),
(2, 6, 3, '2026-12-01', '2027-12-01', 'vigente');

-- 7. Pagos (Escenario 2: María Gómez paga 300 € con tarjeta)
INSERT INTO Pagos (pagoId, inscripcionId, fecha, importe, metodoPago, concepto, estado) VALUES
(1, 1, '2026-12-01', 35.00, 'efectivo', 'Cuota Mensual Básica Diciembre', 'completado'),
(2, 2, '2026-12-01', 300.00, 'tarjeta', 'Cuota Anual Premium', 'completado');

-- 8. Clases (Escenario 1: Spinning en Sala 1 con máximo 15 participantes)
INSERT INTO Clases (claseId, nombre, descripcion, fecha, horaInicio, duracionMinutos, nivelDificultad, maxParticipantes, entrenadorId, salaId, estado) VALUES
(1, 'Spinning', 'Sesión de ciclismo indoor de alta intensidad', '2026-12-20', '10:00:00', 60, 'intermedio', 15, 3, 1, 'programada'),
(2, 'Yoga Suave', 'Estiramientos y respiración guiada', '2026-12-20', '10:00:00', 60, 'basico', 12, 4, 2, 'programada'),
(3, 'Pilates Core', 'Fortalecimiento abdominal y postural', '2026-12-20', '11:30:00', 45, 'intermedio', 12, 4, 2, 'programada');

-- 9. Reservas válidas (Escenario 1: Juan Pérez reserva Spinning)
INSERT INTO Reservas (socioId, claseId, estado) VALUES
(5, 1, 'activa'),
(6, 1, 'activa'),
(6, 3, 'activa');

-- =====================================================================
-- PRUEBAS DE REGLAS DE NEGOCIO (Descomentar de una en una para demostrar)
-- =====================================================================
-- [RN-01] Fallo esperado: Pedro (socio 7) está inactivo y sin membresía
-- INSERT INTO Reservas (socioId, claseId, estado) VALUES (7, 1, 'activa');

-- [RN-02] Fallo esperado: Clase en Sala 1 (aforo 20) con 30 participantes
-- INSERT INTO Clases (nombre, fecha, horaInicio, duracionMinutos, nivelDificultad, maxParticipantes, entrenadorId, salaId)
-- VALUES ('Mega Spinning', '2026-12-21', '10:00:00', 60, 'avanzado', 30, 3, 1);

-- [RN-03] Fallo esperado: Juan (socio 5) ya tiene Spinning a las 10:00 y quiere Yoga a las 10:00
-- INSERT INTO Reservas (socioId, claseId, estado) VALUES (5, 2, 'activa');

-- [RN-04] Fallo esperado: Entrenador 3 ya da Spinning de 10:00 a 11:00 el 2026-12-20
-- INSERT INTO Clases (nombre, fecha, horaInicio, duracionMinutos, nivelDificultad, maxParticipantes, entrenadorId, salaId)
-- VALUES ('Cardio Express', '2026-12-20', '10:30:00', 45, 'basico', 10, 3, 3);
