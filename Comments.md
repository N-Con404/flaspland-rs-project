train(Z) = Z -> Train ID
start(Z, (X,Y) T, d) = (train_ID, (startX, startY), timestep, direction)
end(Z, (X,Y), T) = (train_ID, (endX, endY), timestep)

Limit waiting? Enforce max waiting time
Enforce shortest path