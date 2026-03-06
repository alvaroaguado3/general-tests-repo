

# Create a manual Gradient Descent


# Define data 
x <- c(0,4,5,8,9); y <- c(0,1,4,5,6)
n_samples <- length(x)

# Set Learning Rate
learning_rate <- 0.01

# Set starting point for intercept and slope
w <- 0; b <- 0
y_hat <- x*w + b

# Define loss function (MSE)
loss <- sum((y_hat - y)^2) / n_samples

# Create the gradient. Partial derivative with respect to w and to b
# Normalized by number of samples for stable convergence
g_loss <- function(w, b){
  residuals <- x*w + b - y
  grad_w <- sum(2 * residuals * x) / n_samples
  grad_b <- sum(2 * residuals) / n_samples
  c(grad_w, grad_b)
}

# Create update function (Gradient Descent)
i <- 1
max_iterations <- 10000
tolerance <- 1e-6

# Print Initial results
print(paste("Initial Loss:",loss," at iteration:",i))
print(paste("coefficient x:",w," intercept:", b))

# Store results for visualization
iterations <- list()
losses <- c()
weights <- c()
intercepts <- c()

# Store initial state
losses <- c(losses, loss)
weights <- c(weights, w)
intercepts <- c(intercepts, b)
iterations[[1]] <- data.frame(x = x, y_hat = x*w + b, iteration = i, loss = loss)

while(i < max_iterations){
    # Update values
    gradients <- g_loss(w, b)
    w <- w - learning_rate * gradients[1]
    b <- b - learning_rate * gradients[2]

    # Compute new loss 
    y_hat <- x*w + b
    new_loss <- sum((y_hat - y)^2) / n_samples
    
    # Check for convergence
    if(abs(new_loss - loss) < tolerance){
        loss <- new_loss
        i <- i + 1
        break
    }
    
    loss <- new_loss

    # Store snapshot every N iterations
    if(i %% 10 == 0){
        iterations[[length(iterations)+1]] <- data.frame(
            x = x,
            y_hat = y_hat,
            iteration = i,
            loss = loss
        )
    }
    
    # Store metrics for tracking
    losses <- c(losses, loss)
    weights <- c(weights, w)
    intercepts <- c(intercepts, b)

    # Print Results (less frequently)
    if(i %% 100 == 0){
        print(paste("Loss:",round(loss, 8)," at iteration:",i))
        print(paste("coefficient x:",round(w, 6)," intercept:",round(b, 6)))
    }
    
    i <- i + 1
}

# Converged - print final results
print(paste("Converged! Final Loss:",round(loss, 8)," at iteration:",i-1))
print(paste("Final coefficient x:",round(w, 6)," intercept:",round(b, 6)))
print("")

# Compare to OLS solution (closed-form)
ols_fit <- lm(y~x)
print("OLS Solution:")
print(ols_fit)
print("")
print("Comparison:")
print(paste("Gradient Descent - slope (w):", round(w, 6), ", intercept (b):", round(b, 6)))
print(paste("OLS Solution    - slope:", round(coef(ols_fit)[2], 6), ", intercept:", round(coef(ols_fit)[1], 6)))



# Create animated GIF showing the evolution of the fit line
library(gifski)

# Prepare output path for GIF (save in working directory)
gif_path <- "r/experiments/gradient_descent_animation.gif"

# Create GIF with snapshots
cat("Creating animated GIF...\n")
gifski::save_gif(
    {
        for(snapshot in iterations) {
            # Create the plot for this snapshot
            plot(x, y, 
                 main=paste("Gradient Descent - Iteration", snapshot$iteration[1], 
                           "\nLoss:", round(snapshot$loss[1], 6)),
                 xlab="x", ylab="y",
                 pch=16, cex=1.5, col="black",
                 ylim=c(-1, 7), xlim=c(-1, 10))
            
            # Add the fitting line
            lines(x, snapshot$y_hat, col="red", lwd=3)
            
            # Add OLS reference line
            lines(x, predict(ols_fit), col="green", lwd=2, lty=2)
            
            # Add legend
            legend("topleft", c("Data", "GD Fit", "OLS Fit"), 
                   col=c("black", "red", "green"), 
                   pch=c(16, NA, NA), 
                   lty=c(NA, 1, 2),
                   lwd=c(NA, 3, 2),
                   cex=0.9)
            
            # Add grid
            grid(col="gray80", lty=3)
        }
    },
    gif_path,
    width=600, height=500, delay=0.1
)
cat("GIF saved to:", gif_path, "\n")

# Visualize convergence metrics (static plots)
par(mfrow=c(2,2))

# Plot 1: Loss over iterations
plot(losses, type="l", xlab="Iteration", ylab="Loss (MSE)", main="Loss Convergence", col="blue", lwd=2)
grid()

# Plot 2: Weight (slope) over iterations
plot(weights, type="l", xlab="Iteration", ylab="Weight (w)", main="Weight (Slope) Convergence", col="red", lwd=2)
abline(h=coef(ols_fit)[2], col="green", lty=2, lwd=2)
legend("topright", c("GD", "OLS"), col=c("red", "green"), lty=c(1, 2), lwd=2)

# Plot 3: Intercept over iterations
plot(intercepts, type="l", xlab="Iteration", ylab="Intercept (b)", main="Intercept Convergence", col="purple", lwd=2)
abline(h=coef(ols_fit)[1], col="green", lty=2, lwd=2)
legend("topright", c("GD", "OLS"), col=c("purple", "green"), lty=c(1, 2), lwd=2)

# Plot 4: Final fit
final_y_hat <- x*w + b
plot(x, y, main="Final Linear Fit: Gradient Descent vs OLS", pch=16, cex=1.5, ylim=c(-1,7))
lines(x, final_y_hat, col="red", lwd=2.5)
lines(x, predict(ols_fit), col="green", lwd=2.5, lty=2)
legend("topleft", c("Data", "GD", "OLS"), col=c("black", "red", "green"), pch=c(16, NA, NA), lty=c(NA, 1, 2), lwd=c(NA, 2.5, 2.5))



