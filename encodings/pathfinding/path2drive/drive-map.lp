  
  map(Z,D-1, -1)   :- start(Z,_,D,_).
{ map(Z,D+1,P  ) } :-  map(Z,D,P), not end_of_path(Z,P), D<h.
  map(Z,D+1,P+1)   :-  map(Z,D,P), not map(Z,D+1,P), path(Z,_,P+1), D<h.
                   :- path(Z,_,P), not map(Z,  _,P).
      drive(Z,C,D) :- path(Z,C,P), map(Z,D,P).


% Speed
entered(Z,D,P) :- map(Z,D,P), not map(Z, D-1, P), P>=0.

arrived (Z,D) :- map(Z,D,P), end_of_path(Z,P).
:- arrived(Z,D), global(G), D>=G.


%Stay on P for speed-1 timesteps:
map(Z,D+K,P) :- entered(Z,D,P), transit_cell_in(Z,S), K = 1..S-1, D+K <= h, not end_of_path(Z,P).

#minimize { D,Z : arrived(Z,D) }.


%Apparently D stands for T (timestep) here
#show arrived/2.
#show end_of_path/2.