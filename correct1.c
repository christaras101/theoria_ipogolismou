#include "kappalib.h"
#include <math.h>
#include <stdlib.h>


struct Circle;
typedef struct Circle {
    double radius;
    double x, y;
    void (*setLocation)(struct Circle *self, double newX, double newY);
    double (*getArea)(struct Circle *self);
} Circle;

void setLocation(struct Circle *self, double newX, double newY) {
    self->x = newX;
    self->y = newY;
}
double getArea(struct Circle *self) {
    return 3.14159 * (pow(self->radius, 2.0));
}

Circle ctor_Circle = { .setLocation = setLocation, .getArea = getArea };


const int MAX_CIRCLES = 5;

int main() {
    int i;
    Circle myCircle = ctor_Circle;
    myCircle.radius = 10.0;
    myCircle.setLocation(&myCircle, 0.0, 5.0);
    double* areas = (double*)malloc(MAX_CIRCLES * sizeof(double));
    for(int elm = 0; elm < MAX_CIRCLES; elm++) {
        areas[elm] = myCircle.getArea(&myCircle) * elm;
    }
    writeText("Generated Circle Areas:\n");
    for(i = 0; i <= MAX_CIRCLES - 1; i++) {
    writeReal(areas[i]);
    writeText("\n");
    }
    return 0;
}

