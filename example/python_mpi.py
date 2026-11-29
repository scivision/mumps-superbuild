"""Two-process demonstration of the mumps_superbuild MPI interface."""

import numpy as np
from mpi4py import MPI
from scipy.sparse import coo_matrix

from mumps_superbuild import spsolve


def main() -> None:
    comm = MPI.COMM_WORLD
    if comm.size < 2:
        raise RuntimeError("Run this demonstration with at least two MPI ranks")

    matrix = None
    rhs = None
    if comm.rank == 0:
        matrix = coo_matrix(np.array([[4.0, 1.0], [1.0, 3.0]]))
        rhs = np.array([1.0, 2.0])

    solution = spsolve(matrix, rhs, comm=comm)
    if comm.rank == 0:
        residual = np.linalg.norm(matrix @ solution - rhs)
        print(f"solution: {solution}")
        print(f"residual: {residual}")
        if residual >= 1e-12:
            raise AssertionError(f"MUMPS solve residual is too large: {residual}")


if __name__ == "__main__":
    main()
