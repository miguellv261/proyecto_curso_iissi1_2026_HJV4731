iissifit-- =====================================================================
-- 1. CREACIÓN DE BASE DE DATOS, TABLAS Y RESTRICCIONES (IISSIFIT - 3FN)
-- =====================================================================

CREATE DATABASE IF NOT EXISTS iissifit
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE iissifit;

-- Borrado en orden inverso de dependencias para poder re-ejecutar sin fallos
DROP TABLE IF EXISTS Pagos;
DROP TABLE IF EXISTS Reservas;
DROP TABLE IF EXISTS Clases;
DROP TABLE IF EXISTS Inscripciones;
DROP TABLE IF EXISTS Socios;
DROP TABLE IF EXISTS Entrenadores;
DROP TABLE IF EXISTS Administradores;
DROP TABLE IF EXISTS Membresias;
DROP TABLE IF EXISTS Salas;
DROP TABLE IF EXISTS Usuarios;

-- 1. Tabla Padre: Usuarios (Herencia completa y disjunta)
CREATE TABLE Usuarios (
    usuarioId INT NOT NULL AUTO_INCREMENT,
    dni VARCHAR(15) NOT NULL,
    nombre VARCHAR(60) NOT NULL,
    apellidos VARCHAR(100) NOT NULL,
    email VARCHAR(120) NOT NULL,
    telefono VARCHAR(20) NOT NULL,
    contrasena VARCHAR(255) NOT NULL,
    fechaAlta DATE NOT NULL,
    tipoUsuario ENUM('Socio', 'Entrenador', 'Administrador') NOT NULL,
    PRIMARY KEY (usuarioId),
    CONSTRAINT uq_usuarios_dni UNIQUE (dni),
    CONSTRAINT uq_usuarios_email UNIQUE (email),
    CONSTRAINT chk_usuarios_contrasena CHECK (CHAR_LENGTH(contrasena) >= 6)
);

-- 2. Subtipo: Administradores
CREATE TABLE Administradores (
    usuarioId INT NOT NULL,
    PRIMARY KEY (usuarioId),
    CONSTRAINT fk_admin_usuario FOREIGN KEY (usuarioId)
        REFERENCES Usuarios(usuarioId)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- 3. Subtipo: Entrenadores
CREATE TABLE Entrenadores (
    usuarioId INT NOT NULL,
    especialidad VARCHAR(100) NOT NULL,
    fechaContratacion DATE NOT NULL,
    estadoLaboral ENUM('activo', 'inactivo', 'baja') NOT NULL DEFAULT 'activo',
    PRIMARY KEY (usuarioId),
    CONSTRAINT fk_entrenador_usuario FOREIGN KEY (usuarioId)
        REFERENCES Usuarios(usuarioId)
        ON DELETE CASCADE
        ON UPDATE CASCADE
);

-- 4. Membresías
CREATE TABLE Membresias (
    membresiaId INT NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(80) NOT NULL,
    descripcion TEXT,
    precio DECIMAL(8,2) NOT NULL,
    duracionDias INT NOT NULL,
    serviciosIncluidos TEXT,
    estadoDisponibilidad ENUM('disponible', 'no_disponible') NOT NULL DEFAULT 'disponible',
    PRIMARY KEY (membresiaId),
    CONSTRAINT uq_membresia_nombre UNIQUE (nombre),
    CONSTRAINT chk_membresia_precio CHECK (precio >= 0),
    CONSTRAINT chk_membresia_duracion CHECK (duracionDias > 0)
);

-- 5. Subtipo: Socios
CREATE TABLE Socios (
    usuarioId INT NOT NULL,
    fechaNacimiento DATE NOT NULL,
    direccion VARCHAR(200) NOT NULL,
    estado ENUM('activo', 'inactivo') NOT NULL DEFAULT 'activo',
    membresiaActualId INT NULL,
    fechaInicioMembresia DATE NULL,
    PRIMARY KEY (usuarioId),
    CONSTRAINT fk_socio_usuario FOREIGN KEY (usuarioId)
        REFERENCES Usuarios(usuarioId)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_socio_membresia FOREIGN KEY (membresiaActualId)
        REFERENCES Membresias(membresiaId)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
);

-- 6. Inscripciones (Historial de contrataciones/renovaciones de membresías)
CREATE TABLE Inscripciones (
    inscripcionId INT NOT NULL AUTO_INCREMENT,
    socioId INT NOT NULL,
    membresiaId INT NOT NULL,
    fechaInicio DATE NOT NULL,
    fechaFin DATE NOT NULL,
    estado ENUM('vigente', 'caducada', 'cancelada') NOT NULL DEFAULT 'vigente',
    PRIMARY KEY (inscripcionId),
    CONSTRAINT fk_inscripcion_socio FOREIGN KEY (socioId)
        REFERENCES Socios(usuarioId)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_inscripcion_membresia FOREIGN KEY (membresiaId)
        REFERENCES Membresias(membresiaId)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_inscripcion_fechas CHECK (fechaFin >= fechaInicio)
);

-- 7. Pagos (Composición con Inscripciones: si se borra la inscripción, se borran sus pagos)
CREATE TABLE Pagos (
    pagoId INT NOT NULL AUTO_INCREMENT,
    inscripcionId INT NOT NULL,
    fecha DATE NOT NULL,
    importe DECIMAL(8,2) NOT NULL,
    metodoPago ENUM('efectivo', 'tarjeta', 'transferencia') NOT NULL,
    concepto VARCHAR(150) NOT NULL,
    estado ENUM('completado', 'pendiente', 'anulado') NOT NULL DEFAULT 'completado',
    PRIMARY KEY (pagoId),
    CONSTRAINT fk_pago_inscripcion FOREIGN KEY (inscripcionId)
        REFERENCES Inscripciones(inscripcionId)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT chk_pago_importe CHECK (importe > 0)
);

-- 8. Salas
CREATE TABLE Salas (
    salaId INT NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(80) NOT NULL,
    ubicacion VARCHAR(100) NOT NULL,
    aforoMaximo INT NOT NULL,
    tipoActividad VARCHAR(80) NOT NULL,
    estadoDisponibilidad ENUM('disponible', 'mantenimiento', 'cerrada') NOT NULL DEFAULT 'disponible',
    PRIMARY KEY (salaId),
    CONSTRAINT uq_sala_nombre UNIQUE (nombre),
    CONSTRAINT chk_sala_aforo CHECK (aforoMaximo > 0)
);

-- 9. Clases
CREATE TABLE Clases (
    claseId INT NOT NULL AUTO_INCREMENT,
    nombre VARCHAR(100) NOT NULL,
    descripcion TEXT,
    fecha DATE NOT NULL,
    horaInicio TIME NOT NULL,
    duracionMinutos INT NOT NULL,
    nivelDificultad ENUM('basico', 'intermedio', 'avanzado') NOT NULL,
    maxParticipantes INT NOT NULL,
    entrenadorId INT NOT NULL,
    salaId INT NOT NULL,
    estado ENUM('programada', 'cancelada', 'finalizada') NOT NULL DEFAULT 'programada',
    PRIMARY KEY (claseId),
    CONSTRAINT fk_clase_entrenador FOREIGN KEY (entrenadorId)
        REFERENCES Entrenadores(usuarioId)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_clase_sala FOREIGN KEY (salaId)
        REFERENCES Salas(salaId)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_clase_duracion CHECK (duracionMinutos > 0),
    CONSTRAINT chk_clase_max_participantes CHECK (maxParticipantes > 0)
);

-- 10. Reservas
CREATE TABLE Reservas (
    reservaId INT NOT NULL AUTO_INCREMENT,
    socioId INT NOT NULL,
    claseId INT NOT NULL,
    fechaHoraRealizacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    estado ENUM('activa', 'cancelada') NOT NULL DEFAULT 'activa',
    PRIMARY KEY (reservaId),
    CONSTRAINT fk_reserva_socio FOREIGN KEY (socioId)
        REFERENCES Socios(usuarioId)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_reserva_clase FOREIGN KEY (claseId)
        REFERENCES Clases(claseId)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT uq_reserva_socio_clase UNIQUE (socioId, claseId)
);
